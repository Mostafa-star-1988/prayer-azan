package com.prayerazan.islamic_app

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build

class PrayerAlarmReceiver : BroadcastReceiver() {

    override fun onReceive(context: Context, intent: Intent) {
        val audioPath =
            intent.getStringExtra("audio_path") ?: return

        if (audioPath.isBlank()) return

        val serviceIntent = Intent(
            context,
            AdhanPlaybackService::class.java
        ).apply {
            putExtra("audio_path", audioPath)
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
