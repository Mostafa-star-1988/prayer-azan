
package com.prayerazan.islamic_app

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import org.json.JSONArray
import org.json.JSONObject
import java.io.File

class MainActivity : FlutterActivity() {

    private val channelName =
        "com.prayerazan/adhan_background"

    private val preferencesName =
        "prayer_azan_native"

    private val alarmsKey = "alarms"

    override fun configureFlutterEngine(
        flutterEngine: FlutterEngine
    ) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            channelName
        ).setMethodCallHandler { call, result ->

            when (call.method) {

                "canScheduleExactAlarms" -> {
                    result.success(canScheduleExactAlarms())
                }

                "requestExactAlarmPermission" -> {
                    try {
                        if (
                            Build.VERSION.SDK_INT >= Build.VERSION_CODES.S &&
                            !canScheduleExactAlarms()
                        ) {
                            val intent = Intent(
                                Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM,
                                Uri.parse("package:$packageName")
                            )
                            startActivity(intent)
                            result.success(false)
                        } else {
                            result.success(true)
                        }
                    } catch (e: Exception) {
                        result.error(
                            "PERMISSION_ERROR",
                            e.message,
                            null
                        )
                    }
                }

                "schedulePrayerAlarms" -> {
                    try {
                        val alarms =
                            call.argument<List<Map<String, Any>>>(
                                "alarms"
                            ) ?: emptyList()

                        scheduleAlarms(alarms)
                        result.success(true)

                    } catch (e: Exception) {
                        result.error(
                            "SCHEDULE_ERROR",
                            e.message,
                            null
                        )
                    }
                }

                "cancelPrayerAlarms" -> {
                    try {
                        cancelAllAlarms()
                        result.success(true)

                    } catch (e: Exception) {
                        result.error(
                            "CANCEL_ERROR",
                            e.message,
                            null
                        )
                    }
                }

                "stopAdhan" -> {
                    try {
                        val stopIntent = Intent(
                            this,
                            AdhanPlaybackService::class.java
                        ).apply {
                            action = AdhanPlaybackService.ACTION_STOP
                        }

                        startService(stopIntent)
                        result.success(true)

                    } catch (e: Exception) {
                        result.error(
                            "STOP_ERROR",
                            e.message,
                            null
                        )
                    }
                }

                else -> result.notImplemented()
            }
        }
    }

    private fun canScheduleExactAlarms(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) {
            return true
        }

        val manager =
            getSystemService(Context.ALARM_SERVICE) as AlarmManager

        return manager.canScheduleExactAlarms()
    }

    private fun scheduleAlarms(
        alarms: List<Map<String, Any>>
    ) {
        val alarmManager =
            getSystemService(Context.ALARM_SERVICE) as AlarmManager

        if (!canScheduleExactAlarms()) {
            throw IllegalStateException(
                "لم يتم السماح للتطبيق باستخدام المنبهات الدقيقة"
            )
        }

        cancelAllAlarms()

        val savedAlarms = JSONArray()

        for (item in alarms) {

            val id =
                (item["id"] as Number).toInt()

            val timeMillis =
                (item["timeMillis"] as Number).toLong()

            val adhanAssetPath =
                item["assetPath"] as String

            if (timeMillis <= System.currentTimeMillis()) {
                continue
            }

            val adhanFile = copyFlutterAsset(
                assetPath = adhanAssetPath,
                fileName = "adhan_$id.mp3"
            )

            val duaEnabled =
                item["duaEnabled"] as? Boolean ?: false

            var duaFile: File? = null

            if (duaEnabled) {
                val duaAssetPath =
                    item["duaAssetPath"] as? String

                if (!duaAssetPath.isNullOrBlank()) {
                    duaFile = copyFlutterAsset(
                        assetPath = duaAssetPath,
                        fileName = "dua_$id.mp3"
                    )
                }
            }

            val alarm = JSONObject().apply {
                put("id", id)
                put("timeMillis", timeMillis)
                put("audioPath", adhanFile.absolutePath)
                put("duaEnabled", duaEnabled)
                if (duaFile != null) {
                    put("duaPath", duaFile.absolutePath)
                }
            }

            savedAlarms.put(alarm)

            val alarmIntent =
                Intent(
                    this,
                    PrayerAlarmReceiver::class.java
                ).apply {
                    putExtra("alarm_id", id)
                    putExtra(
                        "audio_path",
                        adhanFile.absolutePath
                    )
                    putExtra("dua_enabled", duaEnabled)

                    if (duaFile != null) {
                        putExtra(
                            "dua_path",
                            duaFile.absolutePath
                        )
                    }
                }

            val pendingIntent =
                PendingIntent.getBroadcast(
                    this,
                    id,
                    alarmIntent,
                    PendingIntent.FLAG_UPDATE_CURRENT or
                        PendingIntent.FLAG_IMMUTABLE
                )

            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                alarmManager.setExactAndAllowWhileIdle(
                    AlarmManager.RTC_WAKEUP,
                    timeMillis,
                    pendingIntent
                )
            } else {
                alarmManager.setExact(
                    AlarmManager.RTC_WAKEUP,
                    timeMillis,
                    pendingIntent
                )
            }
        }

        getSharedPreferences(
            preferencesName,
            Context.MODE_PRIVATE
        ).edit()
            .putString(alarmsKey, savedAlarms.toString())
            .apply()
    }

    private fun copyFlutterAsset(
        assetPath: String,
        fileName: String
    ): File {
        val normalizedPath = assetPath
            .trim()
            .replace("\\\\", "/")
            .removePrefix("/")

        if (normalizedPath.isBlank()) {
            throw IllegalArgumentException(
                "مسار ملف صوت الأذان فارغ"
            )
        }

        val loader = io.flutter.FlutterInjector
            .instance()
            .flutterLoader()

        val lookupKey = loader.getLookupKeyForAsset(normalizedPath)

        val directory = File(filesDir, "adhan_audio")
        if (!directory.exists() && !directory.mkdirs()) {
            throw IllegalStateException(
                "تعذر إنشاء مجلد ملفات الأذان: ${directory.absolutePath}"
            )
        }

        val outputFile = File(directory, fileName)
        val temporaryFile = File(directory, "$fileName.tmp")

        // Flutter versions may return a key with or without the
        // flutter_assets/ prefix. Try the valid AssetManager forms.
        val candidateKeys = linkedSetOf(
            lookupKey,
            "flutter_assets/$normalizedPath",
            normalizedPath
        )

        var lastError: Exception? = null
        var copied = false

        for (key in candidateKeys) {
            try {
                assets.open(key).use { input ->
                    temporaryFile.outputStream().use { output ->
                        input.copyTo(output)
                    }
                }

                if (!temporaryFile.exists() || temporaryFile.length() <= 0L) {
                    throw IllegalStateException(
                        "ملف الصوت فارغ بعد النسخ من: $key"
                    )
                }

                if (outputFile.exists() && !outputFile.delete()) {
                    throw IllegalStateException(
                        "تعذر استبدال ملف الصوت القديم: ${outputFile.absolutePath}"
                    )
                }

                if (!temporaryFile.renameTo(outputFile)) {
                    temporaryFile.copyTo(outputFile, overwrite = true)
                    temporaryFile.delete()
                }

                copied = true
                break
            } catch (error: Exception) {
                lastError = error
                if (temporaryFile.exists()) {
                    temporaryFile.delete()
                }
            }
        }

        if (!copied) {
            throw IllegalStateException(
                "تعذر فتح ملف صوت Flutter: $normalizedPath. " +
                    "المسارات التي تم اختبارها: ${candidateKeys.joinToString()}",
                lastError
            )
        }

        return outputFile
    }

    private fun cancelAllAlarms() {

        val preferences =
            getSharedPreferences(
                preferencesName,
                Context.MODE_PRIVATE
            )

        val saved =
            preferences.getString(alarmsKey, "[]") ?: "[]"

        val alarms = JSONArray(saved)

        val alarmManager =
            getSystemService(Context.ALARM_SERVICE) as AlarmManager

        for (i in 0 until alarms.length()) {

            val id =
                alarms.getJSONObject(i).getInt("id")

            val alarmIntent =
                Intent(
                    this,
                    PrayerAlarmReceiver::class.java
                )

            val pendingIntent =
                PendingIntent.getBroadcast(
                    this,
                    id,
                    alarmIntent,
                    PendingIntent.FLAG_UPDATE_CURRENT or
                        PendingIntent.FLAG_IMMUTABLE
                )

            alarmManager.cancel(pendingIntent)
            pendingIntent.cancel()
        }

        preferences.edit()
            .remove(alarmsKey)
            .apply()
    }
}
