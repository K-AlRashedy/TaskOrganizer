package com.factory.projmgmt.industrial_proj_mgmt

import android.app.Service
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.IBinder
import org.json.JSONObject
import java.io.BufferedReader
import java.io.InputStreamReader
import java.net.HttpURLConnection
import java.net.URL
import java.util.concurrent.atomic.AtomicBoolean

/**
 * Zero-cloud background live notification poller.
 * Polls LAN -> Remote Tailscale URL every 12 seconds so logged-in phones & tablets
 * receive instant Android heads-up alerts even when minimized or locked.
 */
class NotificationPollService : Service() {
    private val running = AtomicBoolean(false)
    private var workerThread: Thread? = null

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val prefs = NotificationHelper.prefs(this)
        val enabled = prefs.getBoolean("enabled", false)
        val token = prefs.getString("access_token", "") ?: ""
        if (!enabled || token.isEmpty()) {
            stopSelf()
            return START_NOT_STICKY
        }

        try {
            val notif = NotificationHelper.buildServiceNotification(this)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                startForeground(
                    NotificationHelper.SERVICE_NOTIF_ID,
                    notif,
                    ServiceInfo.FOREGROUND_SERVICE_TYPE_DATA_SYNC,
                )
            } else {
                startForeground(NotificationHelper.SERVICE_NOTIF_ID, notif)
            }
        } catch (_: Throwable) {
            stopSelf()
            return START_NOT_STICKY
        }

        if (running.compareAndSet(false, true)) {
            workerThread = Thread({ pollLoop() }, "FactoryOpsNotifPoller").apply {
                isDaemon = true
                start()
            }
        }
        return START_STICKY
    }

    override fun onTimeout(startId: Int, fgsType: Int) {
        running.set(false)
        stopSelf()
    }

    override fun onDestroy() {
        running.set(false)
        workerThread?.interrupt()
        workerThread = null
        super.onDestroy()
    }

    private fun pollLoop() {
        while (running.get()) {
            try {
                pollOnce()
            } catch (_: Throwable) {
                // Keep service resilient on transient Wi-Fi transitions
            }
            try {
                Thread.sleep(12_000L)
            } catch (_: InterruptedException) {
                break
            }
        }
    }

    private fun pollOnce() {
        val prefs = NotificationHelper.prefs(this)
        if (!prefs.getBoolean("enabled", false)) {
            running.set(false)
            stopSelf()
            return
        }
        val token = prefs.getString("access_token", "") ?: ""
        if (token.isEmpty()) return

        val lang = prefs.getString("lang", "ar") ?: "ar"
        val lastSeen = NotificationHelper.getLastNotifiedId(this)

        val candidates = linkedSetOf<String>()
        listOf("active_url", "lan_url", "remote_url").forEach { key ->
            val u = (prefs.getString(key, "") ?: "").trim().trimEnd('/')
            if (u.startsWith("http://") || u.startsWith("https://")) {
                candidates.add(u)
            }
        }
        if (candidates.isEmpty()) return

        for (baseUrl in candidates) {
            val responseJson = fetchNotifications(baseUrl, token, lastSeen) ?: continue
            val latestId = responseJson.optLong("latest_id", 0L)
            if (lastSeen == 0L) {
                if (latestId > 0L) {
                    NotificationHelper.setLastNotifiedId(this, latestId)
                }
                return
            }

            val results = responseJson.optJSONArray("results") ?: return
            var maxId = lastSeen
            for (i in 0 until results.length()) {
                val item = results.optJSONObject(i) ?: continue
                val id = item.optLong("id", 0L)
                if (id <= lastSeen) continue
                if (id > maxId) maxId = id

                val title = if (lang == "ar") {
                    item.optString("title_ar", item.optString("title_en", "تحديث جديد"))
                } else {
                    item.optString("title_en", item.optString("title_ar", "New Update"))
                }
                val body = if (lang == "ar") {
                    item.optString("body_ar", item.optString("body_en", ""))
                } else {
                    item.optString("body_en", item.optString("body_ar", ""))
                }
                val chatRoomId = if (item.isNull("chat_room_id")) -1 else item.optInt("chat_room_id", -1)
                val projectId = if (item.isNull("project_id")) -1 else item.optInt("project_id", -1)
                val linkUrl = item.optString("link_url", "")
                val route = when {
                    chatRoomId > 0 -> "/chat/$chatRoomId"
                    projectId > 0 -> "/projects/$projectId"
                    linkUrl.startsWith("/chat") -> "/chat"
                    linkUrl.startsWith("/attendance") -> "/attendance"
                    else -> "/"
                }

                NotificationHelper.showAlertNotification(
                    context = this,
                    notifId = (id % Int.MAX_VALUE).toInt().coerceAtLeast(100),
                    title = title,
                    body = body,
                    route = route,
                )
            }
            if (maxId > lastSeen) {
                NotificationHelper.setLastNotifiedId(this, maxId)
            }
            return
        }
    }

    private fun fetchNotifications(baseUrl: String, token: String, sinceId: Long): JSONObject? {
        var conn: HttpURLConnection? = null
        val isLocalLan = baseUrl.startsWith("http://10.") ||
            baseUrl.startsWith("http://192.168.") ||
            baseUrl.startsWith("http://172.") ||
            baseUrl.startsWith("http://127.")
        return try {
            val url = URL("$baseUrl/api/v1/notifications/?since_id=$sinceId&limit=10")
            conn = (url.openConnection() as HttpURLConnection).apply {
                requestMethod = "GET"
                connectTimeout = if (isLocalLan) 1500 else 10000
                readTimeout = if (isLocalLan) 2500 else 12000
                setRequestProperty("Authorization", "Bearer $token")
                setRequestProperty("Accept", "application/json")
            }
            val code = conn.responseCode
            if (code == 200) {
                val text = BufferedReader(InputStreamReader(conn.inputStream)).use { it.readText() }
                JSONObject(text)
            } else {
                null
            }
        } catch (_: Throwable) {
            null
        } finally {
            conn?.disconnect()
        }
    }
}
