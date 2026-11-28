package com.factory.projmgmt.industrial_proj_mgmt

import android.Manifest
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    companion object {
        private const val CHANNEL_NAME = "com.factory.projmgmt/notifications"
        private const val REQ_POST_NOTIF = 4011
    }

    private var notifChannel: MethodChannel? = null
    private var pendingRoute: String? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        NotificationHelper.ensureChannels(this)
        captureRouteFromIntent(intent)

        notifChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL_NAME).apply {
            setMethodCallHandler { call, result ->
                when (call.method) {
                    "configureAndStart" -> {
                        val accessToken = call.argument<String>("accessToken") ?: ""
                        val lanUrl = call.argument<String>("lanUrl") ?: ""
                        val remoteUrl = call.argument<String>("remoteUrl") ?: ""
                        val activeUrl = call.argument<String>("activeUrl") ?: ""
                        val lang = call.argument<String>("lang") ?: "ar"
                        val lastId = (call.argument<Number>("lastNotifiedId"))?.toLong()

                        NotificationHelper.saveConfig(
                            context = this@MainActivity,
                            enabled = accessToken.isNotEmpty(),
                            accessToken = accessToken,
                            lanUrl = lanUrl,
                            remoteUrl = remoteUrl,
                            activeUrl = activeUrl,
                            lang = lang,
                            lastNotifiedId = lastId,
                        )
                        requestNotificationPermissionIfNeeded()
                        if (accessToken.isNotEmpty()) {
                            startLiveServiceSafely()
                        }
                        result.success(true)
                    }

                    "stopAndClear" -> {
                        NotificationHelper.clearConfig(this@MainActivity)
                        try {
                            stopService(Intent(this@MainActivity, NotificationPollService::class.java))
                        } catch (_: Throwable) {
                        }
                        result.success(true)
                    }

                    "showLocalNotification" -> {
                        val id = (call.argument<Number>("id"))?.toInt() ?: 100
                        val title = call.argument<String>("title") ?: "Factory Ops"
                        val body = call.argument<String>("body") ?: ""
                        val route = call.argument<String>("route") ?: "/"
                        NotificationHelper.setLastNotifiedId(this@MainActivity, id.toLong())
                        NotificationHelper.showAlertNotification(
                            context = this@MainActivity,
                            notifId = id,
                            title = title,
                            body = body,
                            route = route,
                        )
                        result.success(true)
                    }

                    "setLastNotifiedId" -> {
                        val id = (call.argument<Number>("id"))?.toLong() ?: 0L
                        NotificationHelper.setLastNotifiedId(this@MainActivity, id)
                        result.success(true)
                    }

                    "getLastNotifiedId" -> {
                        result.success(NotificationHelper.getLastNotifiedId(this@MainActivity))
                    }

                    "consumePendingRoute" -> {
                        val r = pendingRoute
                        pendingRoute = null
                        result.success(r)
                    }

                    else -> result.notImplemented()
                }
            }
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        val route = intent.getStringExtra(NotificationHelper.EXTRA_ROUTE)
        if (!route.isNullOrEmpty()) {
            pendingRoute = route
            notifChannel?.invokeMethod("onNotificationTap", route)
        }
    }

    private fun captureRouteFromIntent(intent: Intent?) {
        val route = intent?.getStringExtra(NotificationHelper.EXTRA_ROUTE)
        if (!route.isNullOrEmpty()) {
            pendingRoute = route
        }
    }

    private fun requestNotificationPermissionIfNeeded() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            if (checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) {
                requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), REQ_POST_NOTIF)
            }
        }
    }

    private fun startLiveServiceSafely() {
        try {
            val svcIntent = Intent(this, NotificationPollService::class.java)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                startForegroundService(svcIntent)
            } else {
                startService(svcIntent)
            }
        } catch (_: Throwable) {
            // Gracefully ignore if OS restricts FGS launch transiently; foreground Flutter polling still runs
        }
    }
}
