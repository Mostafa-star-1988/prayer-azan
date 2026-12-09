
package com.prayerazan.islamic_app

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import android.util.Log
import io.flutter.FlutterInjector
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import org.json.JSONArray
import org.json.JSONObject
import java.io.File

class MainActivity : FlutterActivity() {

    companion object {
        private const val TAG = "PRAYER_AZAN"
        private const val CHANNEL =
            "com.prayerazan/adhan_background"
        private const val PREFS =
            "prayer_azan_native"
        private const val ALARMS_KEY = "alarms"
    }

    override fun configureFlutterEngine(
        flutterEngine: FlutterEngine
    ) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            CHANNEL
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
                            e.message ?: e.toString(),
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

                        if (alarms.isEmpty()) {
                            throw IllegalArgumentException(
                                "قائمة مواعيد الأذان فارغة"
                            )
                        }

                        scheduleAlarms(alarms)
                        result.success(true)

                    } catch (e: Exception) {
                        Log.e(TAG, "SCHEDULE_ERROR", e)

                        result.error(
                            "SCHEDULE_ERROR",
                            e.message ?: e.toString(),
                            null
                        )
                    }
                }

                "cancelPrayerAlarms" -> {
                    try {
                        cancelAllAlarms()
                        result.success(true)
                    } catch (e: Exception) {
                        Log.e(TAG, "CANCEL_ERROR", e)
                        result.error(
                            "CANCEL_ERROR",
                            e.message ?: e.toString(),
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

                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                            startForegroundService(stopIntent)
                        } else {
                            startService(stopIntent)
                        }

                        result.success(true)
                    } catch (e: Exception) {
                        Log.e(TAG, "STOP_ERROR", e)
                        result.error(
                            "STOP_ERROR",
                            e.message ?: e.toString(),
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
                "صلاحية المنبهات الدقيقة غير مفعّلة"
            )
        }

        val now = System.currentTimeMillis()
        val preparedAlarms = mutableListOf<PreparedAlarm>()

        // تجهيز جميع الملفات أولاً قبل إلغاء المواعيد القديمة.
        for (item in alarms) {

            val id = (item["id"] as? Number)?.toInt()
                ?: throw IllegalArgumentException(
                    "رقم المنبه غير صحيح: ${item["id"]}"
                )

            val timeMillis = (item["timeMillis"] as? Number)?.toLong()
                ?: throw IllegalArgumentException(
                    "وقت المنبه غير صحيح للمنبه $id"
                )

            val assetPath = item["assetPath"] as? String
                ?: throw IllegalArgumentException(
                    "مسار الأذان غير موجود للمنبه $id"
                )

            if (assetPath.isBlank()) {
                throw IllegalArgumentException(
                    "مسار الأذان فارغ للمنبه $id"
                )
            }

            if (timeMillis <= now) {
                continue
            }

            val adhanFile = copyFlutterAsset(
                assetPath,
                "adhan_$id.mp3"
            )

            val duaEnabled =
                item["duaEnabled"] as? Boolean ?: false

            var duaFile: File? = null

            if (duaEnabled) {
                val duaPath =
                    item["duaAssetPath"] as? String

                if (!duaPath.isNullOrBlank()) {
                    duaFile = copyFlutterAsset(
                        duaPath,
                        "dua_$id.mp3"
                    )
                } else {
                    throw IllegalArgumentException(
                        "الدعاء مفعّل لكن مساره غير موجود للمنبه $id"
                    )
                }
            }

            preparedAlarms.add(
                PreparedAlarm(
                    id = id,
                    timeMillis = timeMillis,
                    adhanFile = adhanFile,
                    duaEnabled = duaEnabled,
                    duaFile = duaFile
                )
            )
        }

        if (preparedAlarms.isEmpty()) {
            throw IllegalStateException(
                "لا توجد مواعيد مستقبلية صالحة للجدولة"
            )
        }

        // لا نلغي المواعيد السابقة إلا بعد التأكد من تجهيز الملفات.
        cancelAllAlarms()

        val savedAlarms = JSONArray()
        val scheduledIds = mutableListOf<Int>()

        try {
            for (alarm in preparedAlarms) {

                val savedAlarm = JSONObject().apply {
                    put("id", alarm.id)
                    put("timeMillis", alarm.timeMillis)
                    put("audioPath", alarm.adhanFile.absolutePath)
                    put("duaEnabled", alarm.duaEnabled)

                    if (alarm.duaFile != null) {
                        put(
                            "duaPath",
                            alarm.duaFile.absolutePath
                        )
                    }
                }

                val alarmIntent = Intent(
                    this,
                    PrayerAlarmReceiver::class.java
                ).apply {
                    putExtra("alarm_id", alarm.id)
                    putExtra(
                        "audio_path",
                        alarm.adhanFile.absolutePath
                    )
                    putExtra("dua_enabled", alarm.duaEnabled)

                    if (alarm.duaFile != null) {
                        putExtra(
                            "dua_path",
                            alarm.duaFile.absolutePath
                        )
                    }
                }

                val pendingIntent = PendingIntent.getBroadcast(
                    this,
                    alarm.id,
                    alarmIntent,
                    PendingIntent.FLAG_UPDATE_CURRENT or
                        PendingIntent.FLAG_IMMUTABLE
                )

                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                    alarmManager.setExactAndAllowWhileIdle(
                        AlarmManager.RTC_WAKEUP,
                        alarm.timeMillis,
                        pendingIntent
                    )
                } else {
                    alarmManager.setExact(
                        AlarmManager.RTC_WAKEUP,
                        alarm.timeMillis,
                        pendingIntent
                    )
                }

                scheduledIds.add(alarm.id)
                savedAlarms.put(savedAlarm)
            }

            getSharedPreferences(
                PREFS,
                Context.MODE_PRIVATE
            ).edit()
                .putString(ALARMS_KEY, savedAlarms.toString())
                .commit()

            Log.i(
                TAG,
                "Successfully scheduled ${preparedAlarms.size} alarms"
            )

        } catch (e: Exception) {
            // إلغاء أي منبهات جديدة تم إنشاؤها أثناء المحاولة الفاشلة.
            for (id in scheduledIds) {
                cancelAlarmById(id)
            }

            throw IllegalStateException(
                "فشلت جدولة المواعيد بعد تجهيز ملفات الصوت: ${e.message}",
                e
            )
        }
    }

    private data class PreparedAlarm(
        val id: Int,
        val timeMillis: Long,
        val adhanFile: File,
        val duaEnabled: Boolean,
        val duaFile: File?
    )

    private fun copyFlutterAsset(
        assetPath: String,
        fileName: String
    ): File {

        var normalizedPath = assetPath
            .trim()
            .replace('\\', '/')
            .removePrefix("/")

        // Accept paths copied from Flutter/Android logs or preferences.
        normalizedPath = normalizedPath
            .removePrefix("flutter_assets/")
            .removePrefix("flutter/")

        if (normalizedPath.startsWith("audio/")) {
            normalizedPath = "assets/$normalizedPath"
        }

        if (
            normalizedPath.isBlank() ||
            !normalizedPath.startsWith("assets/audio/")
        ) {
            throw IllegalArgumentException(
                "مسار أصل Flutter غير صالح: $assetPath"
            )
        }

        val loader = FlutterInjector.instance().flutterLoader()

        val lookupKey = loader.getLookupKeyForAsset(normalizedPath)

        val directory = File(filesDir, "adhan_audio")

        if (!directory.exists() && !directory.mkdirs()) {
            throw IllegalStateException(
                "تعذر إنشاء مجلد الصوت: ${directory.absolutePath}"
            )
        }

        val outputFile = File(directory, fileName)
        val temporaryFile = File(directory, "$fileName.tmp")

        val candidateKeys = linkedSetOf(
            lookupKey,
            "flutter_assets/$normalizedPath",
            normalizedPath
        )

        // Flutter asset keys may differ across embedding/build variants.
        // Ask AssetManager for the actual packaged filename instead of
        // assuming the key when filenames contain spaces or punctuation.
        val audioFileName = normalizedPath.substringAfterLast('/')
        val assetDirectories = listOf(
            "flutter_assets/assets/audio",
            "assets/audio",
            "flutter/assets/audio"
        )

        for (assetDirectory in assetDirectories) {
            try {
                val packagedNames = assets.list(assetDirectory).orEmpty()
                val matchedName = packagedNames.firstOrNull {
                    it.equals(audioFileName, ignoreCase = true)
                }
                if (matchedName != null) {
                    candidateKeys.add("$assetDirectory/$matchedName")
                }
            } catch (e: Exception) {
                Log.d(
                    TAG,
                    "Could not list packaged assets at $assetDirectory: ${e.message}"
                )
            }
        }

        var lastError: Exception? = null

        for (key in candidateKeys) {
            try {
                Log.d(
                    TAG,
                    "Trying Flutter asset: $normalizedPath | key: $key"
                )

                assets.open(key).use { input ->
                    temporaryFile.outputStream().use { output ->
                        input.copyTo(output)
                        output.flush()
                    }
                }

                if (
                    !temporaryFile.exists() ||
                    temporaryFile.length() <= 0L
                ) {
                    throw IllegalStateException(
                        "ملف الصوت فارغ: $key"
                    )
                }

                if (
                    outputFile.exists() &&
                    !outputFile.delete()
                ) {
                    throw IllegalStateException(
                        "تعذر حذف ملف الصوت القديم: ${outputFile.absolutePath}"
                    )
                }

                if (!temporaryFile.renameTo(outputFile)) {
                    temporaryFile.copyTo(
                        outputFile,
                        overwrite = true
                    )
                    temporaryFile.delete()
                }

                if (
                    !outputFile.exists() ||
                    outputFile.length() <= 0L
                ) {
                    throw IllegalStateException(
                        "فشل التأكد من الملف المنسوخ: ${outputFile.absolutePath}"
                    )
                }

                Log.i(
                    TAG,
                    "Audio asset copied successfully: ${outputFile.absolutePath}, size=${outputFile.length()}"
                )

                return outputFile

            } catch (e: Exception) {
                lastError = e

                Log.w(
                    TAG,
                    "Could not open asset using key: $key",
                    e
                )

                if (temporaryFile.exists()) {
                    temporaryFile.delete()
                }
            }
        }

        throw IllegalStateException(
            "تعذر فتح ملف صوت Flutter.\n" +
                "المسار المطلوب: $normalizedPath\n" +
                "مفتاح Flutter: $lookupKey\n" +
                "المسارات المختبرة: ${candidateKeys.joinToString()}\n" +
                "السبب الأخير: ${lastError?.message}",
            lastError
        )
    }

    private fun cancelAlarmById(id: Int) {
        val intent = Intent(
            this,
            PrayerAlarmReceiver::class.java
        )

        val pendingIntent = PendingIntent.getBroadcast(
            this,
            id,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or
                PendingIntent.FLAG_IMMUTABLE
        )

        val manager =
            getSystemService(Context.ALARM_SERVICE) as AlarmManager

        manager.cancel(pendingIntent)
        pendingIntent.cancel()
    }

    private fun cancelAllAlarms() {
        val preferences = getSharedPreferences(
            PREFS,
            Context.MODE_PRIVATE
        )

        val saved = preferences.getString(
            ALARMS_KEY,
            "[]"
        ) ?: "[]"

        val alarms = JSONArray(saved)

        for (i in 0 until alarms.length()) {
            val id = alarms.getJSONObject(i).getInt("id")
            cancelAlarmById(id)
        }

        preferences.edit()
            .remove(ALARMS_KEY)
            .commit()
    }
}
