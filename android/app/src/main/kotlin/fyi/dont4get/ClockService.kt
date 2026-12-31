package fyi.dont4get

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.media.AudioAttributes
import android.media.AudioManager
import android.media.MediaPlayer
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.PowerManager
import android.os.VibrationEffect
import android.os.Vibrator
import android.util.Log

/** Keeps the clock alive in the background: notification, bubble and alarm sound. */
class ClockService : Service() {
    private val handler = Handler(Looper.getMainLooper())
    private val bubble by lazy { ClockBubble(this) }
    private var player: MediaPlayer? = null
    private var ringing = false
    private var lastStartId = 0
    private var notified: Pair<ClockStatus, ClockStatus>? = null

    private val tick = object : Runnable {
        override fun run() {
            val now = ClockStore.now()
            val state = ClockStore.load(this@ClockService)
            if (state.ringIfDue(now) != state) {
                ClockStore.update(this@ClockService) { it.ringIfDue(now) }
                return
            }
            updateBubble(state)
            handler.postDelayed(this, TICK_MILLIS)
        }
    }

    private val silence = Runnable {
        ClockStore.update(this) { it.resetTimer() }
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        instance = this
        createChannels()
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        lastStartId = startId
        notified = null
        val state = ClockStore.load(this)
        // Android requires this call for every start request, even to stop right after.
        startInForeground(state)
        if (intent?.action == ACTION_STOP_ALARM) {
            ClockStore.update(this) { it.resetTimer() }
        } else {
            refresh(state)
        }
        return START_STICKY
    }

    override fun onDestroy() {
        if (instance === this) {
            instance = null
        }
        handler.removeCallbacksAndMessages(null)
        stopRinging()
        bubble.hide()
        super.onDestroy()
    }

    fun refresh(state: ClockState) {
        handler.removeCallbacks(tick)
        if (!state.isActive) {
            stopRinging()
            bubble.hide()
            stopForeground(STOP_FOREGROUND_REMOVE)
            // Does not stop when a newer start request is still pending.
            if (stopSelfResult(lastStartId)) {
                instance = null
            }
            return
        }
        startInForeground(state)
        if (state.timerStatus == ClockStatus.RINGING) startRinging() else stopRinging()
        handler.post(tick)
    }

    private fun updateBubble(state: ClockState) {
        if (ClockStore.appVisible) {
            bubble.hide()
            return
        }
        val now = ClockStore.now()
        val lines = buildList {
            when (state.timerStatus) {
                ClockStatus.RUNNING -> add(ClockState.format(state.remaining(now), roundUp = true))
                ClockStatus.RINGING -> add(ClockState.format(0, roundUp = true))
                else -> Unit
            }
            if (state.stopwatchStatus == ClockStatus.RUNNING) {
                add(ClockState.format(state.elapsed(now), roundUp = false))
            }
        }
        bubble.show(lines, highlighted = state.timerStatus == ClockStatus.RINGING)
    }

    private fun startRinging() {
        if (ringing) {
            return
        }
        ringing = true
        val attributes = AudioAttributes.Builder()
            .setUsage(AudioAttributes.USAGE_ALARM)
            .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
            .build()
        try {
            player = MediaPlayer.create(
                this,
                R.raw.timer_alarm,
                attributes,
                getSystemService(AudioManager::class.java).generateAudioSessionId(),
            )?.apply {
                setWakeMode(this@ClockService, PowerManager.PARTIAL_WAKE_LOCK)
                isLooping = true
                start()
            }
        } catch (e: Exception) {
            Log.e(TAG, "could not play the alarm", e)
        }
        getSystemService(Vibrator::class.java)
            ?.vibrate(VibrationEffect.createWaveform(longArrayOf(0, 500, 500), 0), attributes)
        handler.postDelayed(silence, MAX_RING_MILLIS)
    }

    private fun stopRinging() {
        if (!ringing) {
            return
        }
        ringing = false
        handler.removeCallbacks(silence)
        player?.release()
        player = null
        getSystemService(Vibrator::class.java)?.cancel()
    }

    private fun startInForeground(state: ClockState) {
        val key = state.timerStatus to state.stopwatchStatus
        if (notified == key && state.timerStatus != ClockStatus.RUNNING) {
            return
        }
        notified = key
        val notification = buildNotification(state)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            startForeground(
                NOTIFICATION_ID,
                notification,
                ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE,
            )
        } else {
            startForeground(NOTIFICATION_ID, notification)
        }
    }

    private fun buildNotification(state: ClockState): Notification {
        val ringingNow = state.timerStatus == ClockStatus.RINGING
        val builder = Notification.Builder(this, if (ringingNow) CHANNEL_ALARM else CHANNEL_RUNNING)
            .setSmallIcon(R.drawable.ic_stat_clock)
            .setContentIntent(openAppIntent(this))
            .setOngoing(true)
            .setOnlyAlertOnce(!ringingNow)
            .setVisibility(Notification.VISIBILITY_PUBLIC)
        val now = ClockStore.now()
        val wall = System.currentTimeMillis()
        when {
            ringingNow -> {
                val stop = PendingIntent.getForegroundService(
                    this,
                    1,
                    Intent(this, ClockService::class.java).setAction(ACTION_STOP_ALARM),
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
                )
                builder.setContentTitle("Termino el timer")
                    .setCategory(Notification.CATEGORY_ALARM)
                    .addAction(Notification.Action.Builder(null, "Detener", stop).build())
            }
            state.timerStatus == ClockStatus.RUNNING ->
                builder.setContentTitle("Timer en curso")
                    .setWhen(wall + state.remaining(now))
                    .setShowWhen(true)
                    .setUsesChronometer(true)
                    .setChronometerCountDown(true)
            else ->
                builder.setContentTitle("Cronometro en curso")
                    .setWhen(wall - state.elapsed(now))
                    .setShowWhen(true)
                    .setUsesChronometer(true)
        }
        return builder.build()
    }

    private fun createChannels() {
        val running = NotificationChannel(
            CHANNEL_RUNNING,
            "Tiempo en curso",
            NotificationManager.IMPORTANCE_LOW,
        )
        val alarm = NotificationChannel(
            CHANNEL_ALARM,
            "Fin del timer",
            NotificationManager.IMPORTANCE_HIGH,
        ).apply {
            // The service plays its own looping sound and vibration.
            setSound(null, null)
            enableVibration(false)
        }
        getSystemService(NotificationManager::class.java)
            .createNotificationChannels(listOf(running, alarm))
    }

    companion object {
        const val EXTRA_OPEN_CLOCK = "open_clock"
        private const val ACTION_STOP_ALARM = "fyi.dont4get.STOP_ALARM"
        private const val CHANNEL_RUNNING = "clock_running"
        private const val CHANNEL_ALARM = "clock_alarm"
        private const val NOTIFICATION_ID = 10
        private const val TICK_MILLIS = 250L
        private const val MAX_RING_MILLIS = 5 * 60_000L
        private const val TAG = "D4G"

        private var instance: ClockService? = null

        fun sync(context: Context, state: ClockState) {
            val running = instance
            when {
                running != null -> running.refresh(state)
                state.isActive -> try {
                    context.startForegroundService(Intent(context, ClockService::class.java))
                } catch (e: IllegalStateException) {
                    Log.e(TAG, "could not start the clock service", e)
                }
            }
        }

        fun openIntent(context: Context): Intent =
            Intent(context, MainActivity::class.java)
                .putExtra(EXTRA_OPEN_CLOCK, true)
                .addFlags(
                    Intent.FLAG_ACTIVITY_NEW_TASK or
                        Intent.FLAG_ACTIVITY_SINGLE_TOP or
                        Intent.FLAG_ACTIVITY_CLEAR_TOP
                )

        fun openAppIntent(context: Context): PendingIntent = PendingIntent.getActivity(
            context,
            2,
            openIntent(context),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }
}
