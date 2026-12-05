package com.contextos.app

import android.app.ActivityManager
import android.app.NotificationManager
import android.content.Context
import android.content.Intent
import android.media.AudioManager
import android.os.Build
import android.os.PowerManager
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.RandomAccessFile

class MainActivity : FlutterActivity() {
    private val channelName = "com.contextos.app/system"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getDeviceMetrics" -> result.success(collectDeviceMetrics())
                    "setRingerMode" -> {
                        val mode = call.argument<String>("mode") ?: "normal"
                        result.success(applyRingerMode(mode))
                    }
                    "openNotificationPolicySettings" -> {
                        val intent = Intent(Settings.ACTION_NOTIFICATION_POLICY_ACCESS_SETTINGS)
                        intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        startActivity(intent)
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun collectDeviceMetrics(): Map<String, Any> {
        val powerManager = getSystemService(Context.POWER_SERVICE) as PowerManager
        val activityManager = getSystemService(Context.ACTIVITY_SERVICE) as ActivityManager
        val audioManager = getSystemService(Context.AUDIO_SERVICE) as AudioManager
        val notificationManager =
            getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager

        val memInfo = ActivityManager.MemoryInfo()
        activityManager.getMemoryInfo(memInfo)

        val totalMemMb = (memInfo.totalMem / (1024 * 1024)).toDouble()
        val availMemMb = (memInfo.availMem / (1024 * 1024)).toDouble()
        val memoryUsagePct = if (totalMemMb > 0) {
            ((totalMemMb - availMemMb) / totalMemMb * 100.0).coerceIn(0.0, 100.0)
        } else {
            0.0
        }

        val isInteractive = powerManager.isInteractive
        val isPowerSaveMode = powerManager.isPowerSaveMode
        val isDndGranted = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            notificationManager.isNotificationPolicyAccessGranted
        } else {
            true
        }

        val ringerMode = when (audioManager.ringerMode) {
            AudioManager.RINGER_MODE_SILENT -> "silent"
            AudioManager.RINGER_MODE_VIBRATE -> "vibrate"
            else -> "normal"
        }

        val runningProcesses = activityManager.runningAppProcesses?.size ?: 1
        val cpuEstimate = readCpuLoadEstimate()

        return mapOf(
            "isInteractive" to isInteractive,
            "isPowerSaveMode" to isPowerSaveMode,
            "isDndPolicyGranted" to isDndGranted,
            "ringerMode" to ringerMode,
            "memoryUsagePercent" to memoryUsagePct,
            "availableMemoryMb" to availMemMb,
            "runningProcesses" to runningProcesses,
            "cpuUsagePercent" to cpuEstimate
        )
    }

    private fun applyRingerMode(mode: String): Boolean {
        return try {
            val notificationManager =
                getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            val audioManager = getSystemService(Context.AUDIO_SERVICE) as AudioManager

            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M &&
                !notificationManager.isNotificationPolicyAccessGranted
            ) {
                return false
            }

            audioManager.ringerMode = when (mode) {
                "silent" -> AudioManager.RINGER_MODE_SILENT
                "vibrate" -> AudioManager.RINGER_MODE_VIBRATE
                else -> AudioManager.RINGER_MODE_NORMAL
            }
            true
        } catch (_: SecurityException) {
            false
        }
    }

    private fun readCpuLoadEstimate(): Double {
        return try {
            RandomAccessFile("/proc/stat", "r").use { reader ->
                val line = reader.readLine() ?: return 18.0
                val tokens = line.trim().split(Regex("\\s+"))
                if (tokens.size < 5) return 18.0
                val user = tokens[1].toLong()
                val nice = tokens[2].toLong()
                val system = tokens[3].toLong()
                val idle = tokens[4].toLong()
                val total = user + nice + system + idle
                if (total == 0L) 18.0 else ((total - idle).toDouble() / total.toDouble()) * 100.0
            }
        } catch (_: Exception) {
            // /proc/stat is restricted on newer Android APIs; fallback gracefully
            18.0
        }
    }
}
