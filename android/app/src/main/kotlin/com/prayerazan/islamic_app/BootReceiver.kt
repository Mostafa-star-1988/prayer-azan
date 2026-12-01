
package com.prayerazan.islamic_app

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build
import org.json.JSONArray

class BootReceiver : BroadcastReceiver() {

    override fun onReceive(context: Context, intent: Intent?) {
        val action = intent?.action

        val supportedActions = setOf(
            Intent.ACTION_BOOT_COMPLETED,
            Intent.ACTION_MY_PACKAGE_REPLACED,
            Intent.ACTION_TIME_CHANGED,
            Intent.ACTION_TIMEZONE_CHANGED
        )

        if (action !in supportedActions) return

        val pendingResult = goAsync()

        Thread {
            try {
                restoreAlarms(context)
            } catch (e: Exception) {
                e.printStackTrace()
            } finally {
                pendingResult.finish()
            }
        }.start()
    }

    private fun restoreAlarms(context: Context) {
        val preferences = context.getSharedPreferences(
            "prayer_azan_native",
            Context.MODE_PRIVATE
        )

        val saved = preferences.getString("alarms", "[]") ?: "[]"
        val alarms = JSONArray(saved)

        val alarmManager =
            context.getSystemService(Context.ALARM_SERVICE) as AlarmManager

        val updatedAlarms = JSONArray()
        val now = System.currentTimeMillis()

        for (i in 0 until alarms.length()) {
            val item = alarms.getJSONObject(i)

            val id = item.getInt("id")
            val timeMillis = item.getLong("timeMillis")
            val audioPath = item.getString("audioPath")

            if (timeMillis <= now) continue

            val alarmIntent = Intent(
                context,
                PrayerAlarmReceiver::class.java
            ).apply {
                putExtra("alarm_id", id)
                putExtra("audio_path", audioPath)
            }

            val pendingIntent = PendingIntent.getBroadcast(
                context,
                id,
                alarmIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or
                    PendingIntent.FLAG_IMMUTABLE
            )

            if (
                Build.VERSION.SDK_INT >= Build.VERSION_CODES.S &&
                !alarmManager.canScheduleExactAlarms()
            ) {
                alarmManager.setAndAllowWhileIdle(
                    AlarmManager.RTC_WAKEUP,
                    timeMillis,
                    pendingIntent
                )
            } else {
                alarmManager.setExactAndAllowWhileIdle(
                    AlarmManager.RTC_WAKEUP,
                    timeMillis,
                    pendingIntent
                )
            }

            updatedAlarms.put(item)
        }

        preferences.edit()
            .putString("alarms", updatedAlarms.toString())
            .apply()
    }
}
