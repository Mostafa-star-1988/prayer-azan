
package com.prayerazan.islamic_app

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build

class PrayerAlarmReceiver : BroadcastReceiver() {

    override fun onReceive(
        context: Context,
        intent: Intent
    ) {
        val audioPath =
            intent.getStringExtra("audio_path")

        if (audioPath.isNullOrBlank()) {
            return
        }

        val duaEnabled =
            intent.getBooleanExtra("dua_enabled", false)

        val duaPath =
            intent.getStringExtra("dua_path")

        val serviceIntent = Intent(
            context,
            AdhanPlaybackService::class.java
        ).apply {
            putExtra("audio_path", audioPath)
            putExtra("dua_enabled", duaEnabled)

            if (duaEnabled && !duaPath.isNullOrBlank()) {
                putExtra("dua_path", duaPath)
            }
        }

        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                context.startForegroundService(serviceIntent)
            } else {
                context.startService(serviceIntent)
            }
        } catch (error: Exception) {
            error.printStackTrace()
        }
    }
}
