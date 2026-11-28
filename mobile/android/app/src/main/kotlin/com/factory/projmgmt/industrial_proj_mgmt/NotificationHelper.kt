package com.factory.projmgmt.industrial_proj_mgmt

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.graphics.BitmapFactory
import android.graphics.Color
import android.media.AudioAttributes
import android.media.RingtoneManager
import android.os.Build

object NotificationHelper {
    const val PREFS_NAME = "factory_ops_notif_prefs"
    const val CHANNEL_ALERTS = "factory_ops_alerts_v1"
    const val CHANNEL_SERVICE = "factory_ops_live_sync_v1"
    const val SERVICE_NOTIF_ID = 9001
    const val EXTRA_ROUTE = "notif_route"

    fun prefs(context: Context) =
        context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)

    fun saveConfig(
        context: Context,
        enabled: Boolean,
        accessToken: String,
        lanUrl: String,
        remoteUrl: String,
        activeUrl: String,
        lang: String,
        lastNotifiedId: Long? = null,
    ) {
        val editor = prefs(context).edit()
            .putBoolean("enabled", enabled)
            .putString("access_token", accessToken)
            .putString("lan_url", lanUrl.trimEnd('/'))
            .putString("remote_url", remoteUrl.trimEnd('/'))
            .putString("active_url", activeUrl.trimEnd('/'))
            .putString("lang", if (lang.startsWith("en")) "en" else "ar")
        if (lastNotifiedId != null && lastNotifiedId > getLastNotifiedId(context)) {
            editor.putLong("last_notified_id", lastNotifiedId)
        }
        editor.apply()
    }

    fun clearConfig(context: Context) {
        prefs(context).edit()
            .putBoolean("enabled", false)
            .remove("access_token")
            .apply()
    }

    fun getLastNotifiedId(context: Context): Long =
        prefs(context).getLong("last_notified_id", 0L)

    fun setLastNotifiedId(context: Context, id: Long) {
        if (id > getLastNotifiedId(context)) {
            prefs(context).edit().putLong("last_notified_id", id).apply()
        }
    }

    fun ensureChannels(context: Context) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager

        val alertSound = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)
        val audioAttrs = AudioAttributes.Builder()
            .setUsage(AudioAttributes.USAGE_NOTIFICATION)
            .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
            .build()

        val alertChannel = NotificationChannel(
            CHANNEL_ALERTS,
            "System Updates & Alerts",
            NotificationManager.IMPORTANCE_HIGH,
        ).apply {
            description = "Instant notifications for projects, tasks, site updates, comments, and attendance."
            enableLights(true)
            lightColor = Color.parseColor("#2563EB")
            enableVibration(true)
            vibrationPattern = longArrayOf(0, 180, 90, 180)
            setSound(alertSound, audioAttrs)
            lockscreenVisibility = Notification.VISIBILITY_PUBLIC
            setShowBadge(true)
        }
        nm.createNotificationChannel(alertChannel)

        val svcChannel = NotificationChannel(
            CHANNEL_SERVICE,
            "Live Sync Listener",
            NotificationManager.IMPORTANCE_MIN,
        ).apply {
            description = "Keeps live factory notifications connected over LAN and Tailscale."
            setShowBadge(false)
            enableLights(false)
            enableVibration(false)
            setSound(null, null)
        }
        nm.createNotificationChannel(svcChannel)
    }

    fun buildServiceNotification(context: Context): Notification {
        ensureChannels(context)
        val lang = prefs(context).getString("lang", "ar") ?: "ar"
        val title = if (lang == "ar") "الإشعارات المباشرة مفعّلة" else "Live Notifications Active"
        val body = if (lang == "ar") "متصل بالنظام لاستقبال التحديثات فورياً" else "Connected for instant factory updates"

        val openIntent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val pi = PendingIntent.getActivity(
            context,
            SERVICE_NOTIF_ID,
            openIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(context, CHANNEL_SERVICE)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(context)
        }

        return builder
            .setSmallIcon(R.drawable.ic_notif_status)
            .setContentTitle(title)
            .setContentText(body)
            .setOngoing(true)
            .setContentIntent(pi)
            .setColor(Color.parseColor("#2563EB"))
            .build()
    }

    fun showAlertNotification(
        context: Context,
        notifId: Int,
        title: String,
        body: String,
        route: String,
    ) {
        ensureChannels(context)
        val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager

        val openIntent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
            putExtra(EXTRA_ROUTE, route)
        }
        val pi = PendingIntent.getActivity(
            context,
            notifId,
            openIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

        val largeIcon = try {
            BitmapFactory.decodeResource(context.resources, R.mipmap.ic_launcher)
        } catch (_: Throwable) {
            null
        }

        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(context, CHANNEL_ALERTS)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(context)
                .setPriority(Notification.PRIORITY_HIGH)
                .setDefaults(Notification.DEFAULT_ALL)
        }

        builder
            .setSmallIcon(R.drawable.ic_notif_status)
            .setContentTitle(title)
            .setContentText(body)
            .setStyle(Notification.BigTextStyle().bigText(body))
            .setAutoCancel(true)
            .setContentIntent(pi)
            .setColor(Color.parseColor("#2563EB"))
            .setCategory(Notification.CATEGORY_MESSAGE)
            .setVisibility(Notification.VISIBILITY_PUBLIC)

        if (largeIcon != null) {
            builder.setLargeIcon(largeIcon)
        }

        nm.notify(notifId, builder.build())
    }
}
