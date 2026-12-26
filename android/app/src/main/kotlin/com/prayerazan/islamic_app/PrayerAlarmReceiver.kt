package com.prayerazan.islamic_app

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build
import android.util.Log

class PrayerAlarmReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val audioPath = intent.getStringExtra("audio_path") ?: return
        val scheduled = intent.getLongExtra("time_millis", 0L)
        val now = System.currentTimeMillis()
        if (audioPath.isBlank() || scheduled <= 0L ||
            now < scheduled || now - scheduled > 120_000L) return
        val prefs = context.getSharedPreferences("prayer_azan_playback", Context.MODE_PRIVATE)
        val eventKey = "started_$scheduled"
        if (prefs.getBoolean(eventKey, false)) return
        val serviceIntent = Intent(context, AdhanPlaybackService::class.java).apply {
            putExtra("audio_path", audioPath)
            putExtra("dua_enabled", intent.getBooleanExtra("dua_enabled", false))
            putExtra("dua_path", intent.getStringExtra("dua_path"))
        }
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                context.startForegroundService(serviceIntent)
            } else {
                context.startService(serviceIntent)
            }
            prefs.edit().putBoolean(eventKey, true).apply()
        } catch (error: Exception) {
            Log.e("PRAYER_AZAN", "Could not start prayer audio", error)
        }
    }
}
