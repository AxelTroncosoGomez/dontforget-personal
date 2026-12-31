package fyi.dont4get

import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.ContentValues
import android.content.Context
import android.content.Intent
import android.database.sqlite.SQLiteDatabase
import android.os.Build
import android.util.Log
import java.time.LocalDateTime
import java.time.LocalTime
import java.time.YearMonth
import java.time.ZoneId

/**
 * Posts due notifications and keeps one system alarm set for the next one.
 * Reads the app's database directly because Flutter may not be running.
 */
object Reminders {
    const val CHANNEL_REMINDERS = "reminders"
    const val CHANNEL_BILLS = "bills"
    private const val DATABASE = "d4g.db"
    private const val MIN_SCHEMA = 3
    private const val NOTIFICATION_ID = 20
    private const val SNOOZE_MINUTES = 10L
    private const val RETRY_MINUTES = 5L
    private const val LAST_BILL_ALERT = "bill_alerts_last"
    private const val TAG = "D4G"

    var onChanged: (() -> Unit)? = null

    fun sync(context: Context, now: LocalDateTime = LocalDateTime.now()) {
        createChannels(context)
        val sync = withDatabase(context) { db ->
            val times = listOfNotNull(
                deliverReminders(context, db, now),
                deliverBills(context, db, now),
            )
            removeStale(context, db)
            times.minOrNull()
        }
        // A failed read must not leave the user without the next alarm.
        schedule(context, sync.getOrElse { now.plusMinutes(RETRY_MINUTES) })
        onChanged?.invoke()
    }

    fun complete(context: Context, id: Long) {
        withDatabase(context) { db ->
            db.execSQL("UPDATE reminders SET snoozed_until = NULL WHERE id = ?", arrayOf(id))
            db.execSQL(
                "UPDATE reminders SET state = 'done' WHERE id = ? AND repeat = 'none'",
                arrayOf(id),
            )
        }
        cancel(context, reminderTag(id))
        sync(context)
    }

    fun snooze(context: Context, id: Long, now: LocalDateTime = LocalDateTime.now()) {
        withDatabase(context) { db ->
            db.execSQL(
                "UPDATE reminders SET snoozed_until = ? WHERE id = ?",
                arrayOf(ReminderTimes.format(now.plusMinutes(SNOOZE_MINUTES)), id),
            )
        }
        cancel(context, reminderTag(id))
        sync(context, now)
    }

    private fun deliverReminders(
        context: Context,
        db: SQLiteDatabase,
        now: LocalDateTime,
    ): LocalDateTime? {
        val upcoming = mutableListOf<LocalDateTime>()
        db.rawQuery(
            "SELECT id, text, due, repeat, day, state, snoozed_until FROM reminders " +
                "WHERE state = 'pending' OR snoozed_until IS NOT NULL",
            null,
        ).use { row ->
            while (row.moveToNext()) {
                val id = row.getLong(0)
                val due = ReminderTimes.parse(row.getString(2))
                val repeat = row.getString(3)
                val pending = row.getString(5) == "pending"
                val snoozed = row.getString(6)?.let(ReminderTimes::parse)
                val changes = ContentValues()
                if (snoozed != null) {
                    if (snoozed.isAfter(now)) upcoming += snoozed else changes.putNull("snoozed_until")
                }
                if (pending) {
                    if (due.isAfter(now)) {
                        upcoming += due
                    } else {
                        val next = ReminderTimes.next(due, repeat, row.getInt(4), now)
                        if (next == null) {
                            changes.put("state", "fired")
                        } else {
                            changes.put("due", ReminderTimes.format(next))
                            upcoming += next
                        }
                    }
                }
                if (changes.size() > 0) {
                    db.update("reminders", changes, "id = ?", arrayOf("$id"))
                    postReminder(context, id, row.getString(1))
                }
            }
        }
        return upcoming.minOrNull()
    }

    private fun deliverBills(
        context: Context,
        db: SQLiteDatabase,
        now: LocalDateTime,
    ): LocalDateTime? {
        val enabled = setting(db, "bill_alerts") != "off"
        val time = LocalTime.parse(setting(db, "bill_alerts_time") ?: "10:00")
        val last = setting(db, LAST_BILL_ALERT)?.let(ReminderTimes::parse)
        val alert = ReminderTimes.lastBillAlert(now, time)
        // Without a previous run there is nothing to catch up on.
        if (enabled && last != null && alert.isAfter(last)) {
            val month = ReminderTimes.billMonth(alert.toLocalDate())
            val text = ReminderTimes.billText(month, now.toLocalDate())
            for ((id, name) in unpaidBills(db, month)) {
                post(
                    context,
                    billTag(id, month),
                    builder(context, CHANNEL_BILLS, name, "bills").setContentText(text),
                )
            }
        }
        db.execSQL(
            "INSERT OR REPLACE INTO settings (key, value) VALUES (?, ?)",
            arrayOf(LAST_BILL_ALERT, ReminderTimes.format(now)),
        )
        return if (enabled) ReminderTimes.nextBillAlert(now, time) else null
    }

    private fun unpaidBills(db: SQLiteDatabase, month: YearMonth): Map<Long, String> =
        db.rawQuery(
            "SELECT b.id, b.name FROM bills b LEFT JOIN bill_payments p " +
                "ON p.bill_id = b.id AND p.month = ? " +
                "WHERE b.active = 1 AND b.since <= ? AND COALESCE(p.paid, 0) = 0 ORDER BY b.id",
            arrayOf("$month", "$month"),
        ).use { row ->
            buildMap {
                while (row.moveToNext()) put(row.getLong(0), row.getString(1))
            }
        }

    /** Removes visible notifications of paid bills and deleted or rescheduled reminders. */
    private fun removeStale(context: Context, db: SQLiteDatabase) {
        for (shown in manager(context).activeNotifications) {
            val parts = shown.tag?.split("/") ?: continue
            val stale = when (parts[0]) {
                "bill" -> parts[1].toLong() !in unpaidBills(db, YearMonth.parse(parts[2]))
                "reminder" -> db.rawQuery(
                    "SELECT 1 FROM reminders WHERE id = ? AND (state != 'pending' OR repeat != 'none')",
                    arrayOf(parts[1]),
                ).use { it.count == 0 }
                else -> false
            }
            if (stale) {
                cancel(context, shown.tag)
            }
        }
    }

    private fun postReminder(context: Context, id: Long, text: String) {
        fun action(name: String, label: String) = Notification.Action.Builder(
            null,
            label,
            PendingIntent.getBroadcast(
                context,
                id.toInt(),
                Intent(context, ReminderReceiver::class.java)
                    .setAction(name)
                    .putExtra(ReminderReceiver.EXTRA_ID, id),
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            ),
        ).build()
        post(
            context,
            reminderTag(id),
            builder(context, CHANNEL_REMINDERS, "Recordatorio", "reminders")
                .setContentText(text)
                .setStyle(Notification.BigTextStyle().bigText(text))
                .addAction(action(ReminderReceiver.ACTION_DONE, "Listo"))
                .addAction(action(ReminderReceiver.ACTION_SNOOZE, "En 10 min")),
        )
    }

    private fun builder(
        context: Context,
        channel: String,
        title: String,
        section: String,
    ): Notification.Builder = Notification.Builder(context, channel)
        .setSmallIcon(R.drawable.ic_stat_reminder)
        .setContentTitle(title)
        .setCategory(Notification.CATEGORY_REMINDER)
        .setAutoCancel(true)
        .setContentIntent(OpenRequest.pendingIntent(context, section))

    private fun post(context: Context, tag: String, builder: Notification.Builder) {
        manager(context).notify(tag, NOTIFICATION_ID, builder.build())
    }

    private fun cancel(context: Context, tag: String) {
        manager(context).cancel(tag, NOTIFICATION_ID)
    }

    private fun reminderTag(id: Long) = "reminder/$id"

    private fun billTag(id: Long, month: YearMonth) = "bill/$id/$month"

    private fun manager(context: Context): NotificationManager =
        context.getSystemService(NotificationManager::class.java)

    private fun schedule(context: Context, next: LocalDateTime?) {
        val alarms = context.getSystemService(AlarmManager::class.java)
        val fire = PendingIntent.getBroadcast(
            context,
            0,
            Intent(context, ReminderReceiver::class.java).setAction(ReminderReceiver.ACTION_FIRE),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        if (next == null) {
            alarms.cancel(fire)
            return
        }
        val at = next.atZone(ZoneId.systemDefault()).toInstant().toEpochMilli()
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S || alarms.canScheduleExactAlarms()) {
            alarms.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, fire)
        } else {
            alarms.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, fire)
        }
    }

    private fun createChannels(context: Context) {
        fun channel(id: String, name: String) =
            NotificationChannel(id, name, NotificationManager.IMPORTANCE_HIGH)
                .apply { enableVibration(true) }
        manager(context).createNotificationChannels(
            listOf(
                channel(CHANNEL_REMINDERS, "Recordatorios"),
                channel(CHANNEL_BILLS, "Pagos del mes"),
            )
        )
    }

    private fun setting(db: SQLiteDatabase, key: String): String? =
        db.rawQuery("SELECT value FROM settings WHERE key = ?", arrayOf(key))
            .use { if (it.moveToFirst()) it.getString(0) else null }

    /** Holds null until the app has created or upgraded its database. */
    private fun <T> withDatabase(context: Context, block: (SQLiteDatabase) -> T): Result<T?> {
        val file = context.getDatabasePath(DATABASE)
        if (!file.exists()) {
            return Result.success(null)
        }
        return runCatching {
            // The default error handler deletes a damaged database.
            SQLiteDatabase.openDatabase(file.path, null, SQLiteDatabase.OPEN_READWRITE) {
                Log.e(TAG, "the database is damaged")
            }.use { db -> if (db.version < MIN_SCHEMA) null else block(db) }
        }.onFailure { Log.e(TAG, "could not process the reminders", it) }
    }
}
