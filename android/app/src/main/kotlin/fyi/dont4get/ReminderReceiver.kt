package fyi.dont4get

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/** Handles the alarm, the notification buttons, reboots, updates and clock changes. */
class ReminderReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val app = context.applicationContext
        val id = intent.getLongExtra(EXTRA_ID, -1)
        when (intent.action) {
            ACTION_DONE -> Reminders.complete(app, id)
            ACTION_SNOOZE -> Reminders.snooze(app, id)
            ACTION_TASK_DONE -> Reminders.completeTask(app, id)
            ACTION_TASK_KEEP -> Reminders.keepTask(app, id)
            else -> Reminders.sync(app)
        }
    }

    companion object {
        const val ACTION_FIRE = "fyi.dont4get.REMINDER_FIRE"
        const val ACTION_DONE = "fyi.dont4get.REMINDER_DONE"
        const val ACTION_SNOOZE = "fyi.dont4get.REMINDER_SNOOZE"
        const val ACTION_TASK_DONE = "fyi.dont4get.TASK_DONE"
        const val ACTION_TASK_KEEP = "fyi.dont4get.TASK_KEEP"
        const val EXTRA_ID = "id"
    }
}
