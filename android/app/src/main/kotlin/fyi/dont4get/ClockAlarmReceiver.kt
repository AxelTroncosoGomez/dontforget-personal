package fyi.dont4get

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.PowerManager

class ClockAlarmReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        // Keeps the phone awake until the service starts the sound.
        context.getSystemService(PowerManager::class.java)
            .newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "d4g:timer")
            .acquire(10_000)
        // Tolerates the alarm arriving slightly early.
        ClockStore.update(context.applicationContext) {
            it.ringIfDue(ClockStore.now() + 500)
        }
    }
}
