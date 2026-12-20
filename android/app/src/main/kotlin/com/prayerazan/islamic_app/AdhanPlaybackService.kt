
package com.prayerazan.islamic_app

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.media.AudioAttributes
import android.media.MediaPlayer
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.PowerManager

class AdhanPlaybackService : Service() {

    private var mediaPlayer: MediaPlayer? = null

    private val handler = Handler(Looper.getMainLooper())

    private var duaEnabled = false
    private var duaPath: String? = null
    private var sequenceId = 0

    private var currentStartId = 0

    private var duaRunnable: Runnable? = null

    // Keep the CPU awake during the four-minute post-adhan delay.
    private var duaDelayWakeLock: PowerManager.WakeLock? = null

    companion object {
        private const val CHANNEL_ID = "prayer_azan_full_adhan"
        private const val NOTIFICATION_ID = 7310

        private const val DUA_DELAY_MS = 4L * 60L * 1000L

        const val ACTION_STOP =
            "com.prayerazan.islamic_app.ACTION_STOP_ADHAN"
    }

    override fun onCreate() {
        super.onCreate()
        createNotificationChannel()
    }

    override fun onStartCommand(
        intent: Intent?,
        flags: Int,
        startId: Int
    ): Int {

        currentStartId = startId

        if (intent?.action == ACTION_STOP) {
            stopSequence()
            stopForegroundCompat()
            stopSelf()
            return START_NOT_STICKY
        }

        val audioPath = intent?.getStringExtra("audio_path")

        if (audioPath.isNullOrBlank()) {
            stopSequence()
            stopForegroundCompat()
            stopSelf()
            return START_NOT_STICKY
        }

        sequenceId++

        cancelPendingDua()
        stopCurrentPlayer()

        duaEnabled =
            intent.getBooleanExtra("dua_enabled", false)

        duaPath =
            intent.getStringExtra("dua_path")

        if (duaPath.isNullOrBlank()) {
            duaEnabled = false
            duaPath = null
        }

        try {
            startForeground(
                NOTIFICATION_ID,
                createNotification("جاري تشغيل الأذان")
            )

            playAudio(
                path = audioPath,
                isDua = false,
                activeSequence = sequenceId
            )

        } catch (error: Exception) {
            error.printStackTrace()
            finishService()
        }

        return START_NOT_STICKY
    }

    private fun playAudio(
        path: String,
        isDua: Boolean,
        activeSequence: Int
    ) {
        if (activeSequence != sequenceId) {
            return
        }

        stopCurrentPlayer()

        try {
            if (isDua) {
                updateNotification("جاري تشغيل دعاء الشعراوي")
            } else {
                updateNotification("جاري تشغيل الأذان")
            }

            val player = MediaPlayer()
            mediaPlayer = player

            player.setAudioAttributes(
                AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_MEDIA)
                    .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
                    .build()
            )

            player.setWakeMode(
                applicationContext,
                android.os.PowerManager.PARTIAL_WAKE_LOCK
            )

            player.setOnPreparedListener { preparedPlayer ->

                if (
                    mediaPlayer === preparedPlayer &&
                    activeSequence == sequenceId
                ) {
                    try {
                        preparedPlayer.start()
                    } catch (error: Exception) {
                        error.printStackTrace()
                        finishService()
                    }
                }
            }

            player.setOnCompletionListener { completedPlayer ->

                if (
                    mediaPlayer === completedPlayer &&
                    activeSequence == sequenceId
                ) {
                    releasePlayer(completedPlayer)

                    if (!isDua && duaEnabled && !duaPath.isNullOrBlank()) {
                        scheduleDua(activeSequence)
                    } else {
                        finishService()
                    }
                }
            }

            player.setOnErrorListener { failedPlayer, _, _ ->

                if (
                    mediaPlayer === failedPlayer &&
                    activeSequence == sequenceId
                ) {
                    releasePlayer(failedPlayer)
                    finishService()
                }

                true
            }

            player.setDataSource(path)
            player.prepareAsync()

        } catch (error: Exception) {
            error.printStackTrace()
            finishService()
        }
    }

    private fun scheduleDua(activeSequence: Int) {

        cancelPendingDua()

        acquireDuaDelayWakeLock()

        val runnable = Runnable {

            releaseDuaDelayWakeLock()

            if (activeSequence != sequenceId) {
                return@Runnable
            }

            val path = duaPath

            if (duaEnabled && !path.isNullOrBlank()) {
                playAudio(
                    path = path,
                    isDua = true,
                    activeSequence = activeSequence
                )
            } else {
                finishService()
            }
        }

        duaRunnable = runnable

        handler.postDelayed(
            runnable,
            DUA_DELAY_MS
        )
    }

    private fun cancelPendingDua() {
        duaRunnable?.let {
            handler.removeCallbacks(it)
        }

        duaRunnable = null
        releaseDuaDelayWakeLock()
    }

    private fun acquireDuaDelayWakeLock() {
        releaseDuaDelayWakeLock()

        try {
            val powerManager =
                getSystemService(Context.POWER_SERVICE) as PowerManager

            val wakeLock = powerManager.newWakeLock(
                PowerManager.PARTIAL_WAKE_LOCK,
                "$packageName:AdhanDuaDelay"
            ).apply {
                setReferenceCounted(false)
                acquire(DUA_DELAY_MS + 30_000L)
            }

            duaDelayWakeLock = wakeLock
        } catch (error: Exception) {
            error.printStackTrace()
        }
    }

    private fun releaseDuaDelayWakeLock() {
        val wakeLock = duaDelayWakeLock
        duaDelayWakeLock = null

        try {
            if (wakeLock?.isHeld == true) {
                wakeLock.release()
            }
        } catch (error: Exception) {
            error.printStackTrace()
        }
    }

    private fun createNotification(
        message: String
    ): Notification {

        val openAppIntent = Intent(
            this,
            MainActivity::class.java
        )

        val openPendingIntent = PendingIntent.getActivity(
            this,
            100,
            openAppIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or
                PendingIntent.FLAG_IMMUTABLE
        )

        val stopIntent = Intent(
            this,
            AdhanPlaybackService::class.java
        ).apply {
            action = ACTION_STOP
        }

        val stopPendingIntent = PendingIntent.getService(
            this,
            101,
            stopIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or
                PendingIntent.FLAG_IMMUTABLE
        )

        val builder =
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                Notification.Builder(this, CHANNEL_ID)
            } else {
                Notification.Builder(this)
            }

        return builder
            .setContentTitle("PRAYER AZAN")
            .setContentText(message)
            .setSmallIcon(android.R.drawable.ic_lock_idle_alarm)
            .setContentIntent(openPendingIntent)
            // Show adhan controls on the lock screen when device privacy settings allow it.
            .setVisibility(Notification.VISIBILITY_PUBLIC)
            .setCategory(Notification.CATEGORY_ALARM)
            .setOngoing(true)
            .setAutoCancel(false)
            .setOnlyAlertOnce(true)
            // One tap stops the current adhan and its scheduled dua.
            .addAction(
                Notification.Action.Builder(
                    android.R.drawable.ic_menu_close_clear_cancel,
                    "إيقاف الأذان",
                    stopPendingIntent
                ).build()
            )
            .build()
    }

    private fun updateNotification(message: String) {
        val manager =
            getSystemService(Context.NOTIFICATION_SERVICE)
                as NotificationManager

        manager.notify(
            NOTIFICATION_ID,
            createNotification(message)
        )
    }

    private fun createNotificationChannel() {

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {

            val channel = NotificationChannel(
                CHANNEL_ID,
                "تشغيل الأذان",
                NotificationManager.IMPORTANCE_LOW
            ).apply {
                description = "تشغيل الأذان ودعاء الشعراوي"
                setSound(null, null)
            }

            val manager =
                getSystemService(Context.NOTIFICATION_SERVICE)
                    as NotificationManager

            manager.createNotificationChannel(channel)
        }
    }

    private fun stopCurrentPlayer() {
        val player = mediaPlayer
        mediaPlayer = null

        if (player != null) {
            releasePlayer(player)
        }
    }

    private fun releasePlayer(player: MediaPlayer) {

        if (mediaPlayer === player) {
            mediaPlayer = null
        }

        try {
            player.setOnCompletionListener(null)
            player.setOnPreparedListener(null)
            player.setOnErrorListener(null)
        } catch (_: Exception) {
        }

        try {
            if (player.isPlaying) {
                player.stop()
            }
        } catch (_: Exception) {
        }

        try {
            player.reset()
        } catch (_: Exception) {
        }

        try {
            player.release()
        } catch (_: Exception) {
        }
    }

    private fun stopSequence() {
        sequenceId++

        cancelPendingDua()
        stopCurrentPlayer()

        duaEnabled = false
        duaPath = null
    }

    private fun finishService() {
        stopSequence()
        stopForegroundCompat()
        stopSelf()
    }

    private fun stopForegroundCompat() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            stopForeground(STOP_FOREGROUND_REMOVE)
        } else {
            @Suppress("DEPRECATION")
            stopForeground(true)
        }
    }

    override fun onDestroy() {
        stopSequence()
        stopForegroundCompat()
        super.onDestroy()
    }

    override fun onBind(intent: Intent?): IBinder? = null
}
