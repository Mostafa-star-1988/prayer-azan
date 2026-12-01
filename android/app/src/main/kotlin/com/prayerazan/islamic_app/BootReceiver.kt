
package com.prayerazan.islamic_app

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build
import org.json.JSONArray

class BootReceiver : BroadcastReceiver() {

    companion object {
        private const val PREFERENCES_NAME = "prayer_azan_native"
        private const val ALARMS_KEY = "alarms"
    }

    override fun onReceive(context: Context, intent: Intent?) {
        val action = intent?.action ?: return

        val pendingResult = goAsync()

        Thread {
            try {
                when (action) {
                    Intent.ACTION_TIME_CHANGED,
                    Intent.ACTION_TIMEZONE_CHANGED -> {
                        cancelSavedAlarms(context)
                    }

                    Intent.ACTION_BOOT_COMPLETED,
                    Intent.ACTION_MY_PACKAGE_REPLACED,
                    AlarmManager.ACTION_SCHEDULE_EXACT_ALARM_PERMISSION_STATE_CHANGED -> {
                        restoreAlarms(context)
                    }
                }
            } catch (error: Exception) {
                error.printStackTrace()
            } finally {
                pendingResult.finish()
            }
        }.start()
    }

    private fun restoreAlarms(context: Context) {

        val preferences = context.getSharedPreferences(
            PREFERENCES_NAME,
            Context.MODE_PRIVATE
        )

        val saved = preferences.getString(
            ALARMS_KEY,
            "[]"
        ) ?: "[]"

        val alarms = try {
            JSONArray(saved)
        } catch (error: Exception) {
            error.printStackTrace()
            return
        }

        val alarmManager =
            context.getSystemService(Context.ALARM_SERVICE)
                as AlarmManager

        if (
            Build.VERSION.SDK_INT >= Build.VERSION_CODES.S &&
            !alarmManager.canScheduleExactAlarms()
        ) {
            return
        }

        val updatedAlarms = JSONArray()
        val now = System.currentTimeMillis()

        for (i in 0 until alarms.length()) {
            try {
                val item = alarms.getJSONObject(i)

                val id = item.getInt("id")
                val timeMillis = item.getLong("timeMillis")
                val audioPath = item.getString("audioPath")

                if (
                    audioPath.isBlank() ||
                    timeMillis <= now
                ) {
                    continue
                }

                val duaEnabled =
                    item.optBoolean("duaEnabled", false)

                val duaPath =
                    item.optString("duaPath", "")

                val alarmIntent = Intent(
                    context,
                    PrayerAlarmReceiver::class.java
                ).apply {
                    putExtra("alarm_id", id)
                    putExtra("audio_path", audioPath)
                    putExtra("dua_enabled", duaEnabled)

                    if (
                        duaEnabled &&
                        duaPath.isNotBlank() &&
                        duaPath != "null"
                    ) {
                        putExtra("dua_path", duaPath)
                    }
                }

                val pendingIntent = PendingIntent.getBroadcast(
                    context,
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

                updatedAlarms.put(item)

            } catch (error: Exception) {
                error.printStackTrace()
            }
        }

        preferences.edit()
            .putString(
                ALARMS_KEY,
                updatedAlarms.toString()
            )
            .apply()
    }

    private fun cancelSavedAlarms(context: Context) {

        val preferences = context.getSharedPreferences(
            PREFERENCES_NAME,
            Context.MODE_PRIVATE
        )

        val saved = preferences.getString(
            ALARMS_KEY,
            "[]"
        ) ?: "[]"

        val alarms = try {
            JSONArray(saved)
        } catch (error: Exception) {
            error.printStackTrace()

            preferences.edit()
                .remove(ALARMS_KEY)
                .apply()

            return
        }

        val alarmManager =
            context.getSystemService(Context.ALARM_SERVICE)
                as AlarmManager

        for (i in 0 until alarms.length()) {
            try {
                val id = alarms.getJSONObject(i).getInt("id")

                val alarmIntent = Intent(
                    context,
                    PrayerAlarmReceiver::class.java
                )

                val pendingIntent = PendingIntent.getBroadcast(
                    context,
                    id,
                    alarmIntent,
                    PendingIntent.FLAG_UPDATE_CURRENT or
                        PendingIntent.FLAG_IMMUTABLE
                )

                alarmManager.cancel(pendingIntent)
                pendingIntent.cancel()

            } catch (error: Exception) {
                error.printStackTrace()
            }
        }

        preferences.edit()
            .remove(ALARMS_KEY)
            .apply()
    }
}
