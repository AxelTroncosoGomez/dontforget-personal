package fyi.dont4get

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.SystemClock
import android.provider.Settings

/** Persists the clock, keeps the system alarm in step and notifies the UI. */
object ClockStore {
    private const val PREFS = "d4g_clock"

    var onChanged: (() -> Unit)? = null
    var appVisible = false

    fun now(): Long = SystemClock.elapsedRealtime()

    fun load(context: Context): ClockState {
        val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        val total = prefs.getLong("timerTotal", 0)
        // Monotonic readings are meaningless after a reboot.
        if (prefs.getInt("boot", -1) != bootCount(context)) {
            return ClockState(timerTotal = total)
        }
        return ClockState(
            timerStatus = status(prefs.getString("timerStatus", null)),
            timerTotal = total,
            timerEndsAt = prefs.getLong("timerEndsAt", 0),
            timerLeft = prefs.getLong("timerLeft", 0),
            stopwatchStatus = status(prefs.getString("stopwatchStatus", null)),
            stopwatchStartedAt = prefs.getLong("stopwatchStartedAt", 0),
            stopwatchElapsed = prefs.getLong("stopwatchElapsed", 0),
        )
    }

    fun update(context: Context, change: (ClockState) -> ClockState): ClockState {
        val state = change(load(context))
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit()
            .putInt("boot", bootCount(context))
            .putString("timerStatus", state.timerStatus.name)
            .putLong("timerTotal", state.timerTotal)
            .putLong("timerEndsAt", state.timerEndsAt)
            .putLong("timerLeft", state.timerLeft)
            .putString("stopwatchStatus", state.stopwatchStatus.name)
            .putLong("stopwatchStartedAt", state.stopwatchStartedAt)
            .putLong("stopwatchElapsed", state.stopwatchElapsed)
            .apply()
        scheduleAlarm(context, state)
        ClockService.sync(context, state)
        onChanged?.invoke()
        return state
    }

    private fun scheduleAlarm(context: Context, state: ClockState) {
        val alarms = context.getSystemService(AlarmManager::class.java)
        val fire = PendingIntent.getBroadcast(
            context,
            0,
            Intent(context, ClockAlarmReceiver::class.java),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        if (state.timerStatus != ClockStatus.RUNNING) {
            alarms.cancel(fire)
            return
        }
        val at = System.currentTimeMillis() + state.remaining(now())
        alarms.setAlarmClock(
            AlarmManager.AlarmClockInfo(at, OpenRequest.pendingIntent(context, ClockService.SECTION)),
            fire,
        )
    }

    private fun bootCount(context: Context): Int =
        Settings.Global.getInt(context.contentResolver, Settings.Global.BOOT_COUNT, 0)

    private fun status(name: String?): ClockStatus =
        ClockStatus.entries.firstOrNull { it.name == name } ?: ClockStatus.IDLE
}
