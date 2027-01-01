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
import android.os.SystemClock
import android.util.Log
import java.time.Duration
import java.time.LocalDateTime
import java.time.LocalTime
import java.time.YearMonth

/**
 * Posts due notifications and keeps one system alarm set for the next one.
 * Reads the app's database directly because Flutter may not be running.
 */
object Reminders {
    const val CHANNEL_REMINDERS = "reminders"
    const val CHANNEL_BILLS = "bills"
    const val CHANNEL_DIGEST = "digest"
    private const val DATABASE = "d4g.db"
    private const val MIN_SCHEMA = 3
    private const val TASKS_SCHEMA = 4
    const val SUBSCRIPTIONS_SCHEMA = 5
    private const val LAST_DIGEST = "digest_last"
    private const val NOTIFICATION_ID = 20
    private const val SNOOZE_MINUTES = 10L
    private const val RETRY_MINUTES = 5L
    private const val LAST_BILL_ALERT = "bill_alerts_last"
    private const val TAG = "D4G"

    private class NextAlarm(val reminder: LocalDateTime?, val other: LocalDateTime?)

    var onChanged: (() -> Unit)? = null

    /** [fromApp] is true when the user opened the app, instead of an alarm waking it. */
    fun sync(
        context: Context,
        now: LocalDateTime = LocalDateTime.now(),
        fromApp: Boolean = false,
    ) {
        createChannels(context)
        val sync = withDatabase(context) { db ->
            val reminder = deliverReminders(context, db, now, fromApp)
            val bill = deliverBills(context, db, now)
            // After an update, the app upgrades the database when it is opened.
            val digest = if (db.version < TASKS_SCHEMA) null else deliverDigest(context, db, now)
            removeStale(context, db)
            NextAlarm(reminder, listOfNotNull(bill, digest).minOrNull())
        }
        // A failed read must not leave the user without the next alarm.
        schedule(context, sync.getOrElse { NextAlarm(null, now.plusMinutes(RETRY_MINUTES)) })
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
        fromApp: Boolean,
    ): LocalDateTime? {
        val bootedAt = now.minus(Duration.ofMillis(SystemClock.elapsedRealtime()))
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
                    val expected = listOfNotNull(
                        snoozed?.takeUnless { it.isAfter(now) },
                        due.takeIf { pending && !it.isAfter(now) },
                    ).max()
                    if (fromApp && ReminderTimes.wasMissed(expected, now, bootedAt)) {
                        BackgroundAccess.markLate(context, true)
                    }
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

    private fun deliverDigest(
        context: Context,
        db: SQLiteDatabase,
        now: LocalDateTime,
    ): LocalDateTime? {
        val summary = setting(db, "summary") ?: "daily"
        val weekly = summary == "weekly"
        val asksTasks = setting(db, "stale_tasks") != "off"
        val time = LocalTime.parse(setting(db, "digest_time") ?: "09:00")
        val last = setting(db, LAST_DIGEST)?.let(ReminderTimes::parse)
        fun isDue(onMondays: Boolean) =
            last != null && ReminderTimes.lastDigest(now, time, onMondays).isAfter(last)
        if (summary != "off" && isDue(weekly)) {
            val text = Digest.summary(db, now.toLocalDate(), weekly) { unpaidBills(db, it).size }
            if (text != null) {
                val title = if (weekly) "Resumen de la semana" else "Resumen del dia"
                post(
                    context,
                    "summary",
                    builder(context, CHANNEL_DIGEST, title, "home")
                        .setContentText(text.replace("\n", ", "))
                        .setStyle(Notification.BigTextStyle().bigText(text)),
                )
            }
        }
        if (asksTasks && isDue(false)) {
            for ((id, title) in Digest.forgottenTasks(db, now)) {
                postTask(context, id, title)
                db.execSQL(
                    "UPDATE todos SET reminded_at = ? WHERE id = ?",
                    arrayOf(Digest.millis(now), id),
                )
            }
        }
        db.execSQL(
            "INSERT OR REPLACE INTO settings (key, value) VALUES (?, ?)",
            arrayOf(LAST_DIGEST, ReminderTimes.format(now)),
        )
        return when {
            asksTasks || summary == "daily" -> ReminderTimes.nextDigest(now, time, false)
            weekly -> ReminderTimes.nextDigest(now, time, true)
            else -> null
        }
    }

    fun completeTask(context: Context, id: Long) {
        withDatabase(context) { db ->
            db.execSQL(
                "UPDATE todos SET completed = 1, started = 0, updated_at = ? WHERE id = ?",
                arrayOf(System.currentTimeMillis(), id),
            )
        }
        keepTask(context, id)
        onChanged?.invoke()
    }

    /** Only hides the question; it comes back in a week if nothing changes. */
    fun keepTask(context: Context, id: Long) = cancel(context, taskTag(id))

    /** Subscriptions are left out: they charge themselves and are never overdue. */
    private fun unpaidBills(db: SQLiteDatabase, month: YearMonth): Map<Long, String> {
        val accounts = if (db.version < SUBSCRIPTIONS_SCHEMA) "" else "AND b.kind = 'account' "
        return db.rawQuery(
            "SELECT b.id, b.name FROM bills b LEFT JOIN bill_payments p " +
                "ON p.bill_id = b.id AND p.month = ? " +
                "WHERE b.active = 1 AND b.since <= ? AND COALESCE(p.paid, 0) = 0 " +
                accounts + "ORDER BY b.id",
            arrayOf("$month", "$month"),
        ).use { row ->
            buildMap {
                while (row.moveToNext()) put(row.getLong(0), row.getString(1))
            }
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
                "task" -> db.rawQuery(
                    "SELECT 1 FROM todos WHERE id = ? AND completed = 0",
                    arrayOf(parts[1]),
                ).use { it.count == 0 }
                else -> false
            }
            if (stale) {
                cancel(context, shown.tag)
            }
        }
    }

    private fun action(context: Context, name: String, id: Long, label: String) =
        Notification.Action.Builder(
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

    private fun postTask(context: Context, id: Long, title: String) = post(
        context,
        taskTag(id),
        builder(context, CHANNEL_DIGEST, "¿Sigue pendiente?", "todo")
            .setContentText(title)
            .setStyle(Notification.BigTextStyle().bigText(title))
            .addAction(action(context, ReminderReceiver.ACTION_TASK_KEEP, id, "Si, sigue"))
            .addAction(action(context, ReminderReceiver.ACTION_TASK_DONE, id, "Hecha")),
    )

    private fun postReminder(context: Context, id: Long, text: String) {
        post(
            context,
            reminderTag(id),
            builder(context, CHANNEL_REMINDERS, "Recordatorio", "reminders")
                .setContentText(text)
                .setStyle(Notification.BigTextStyle().bigText(text))
                .addAction(action(context, ReminderReceiver.ACTION_DONE, id, "Listo"))
                .addAction(action(context, ReminderReceiver.ACTION_SNOOZE, id, "En 10 min")),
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

    private fun taskTag(id: Long) = "task/$id"

    private fun billTag(id: Long, month: YearMonth) = "bill/$id/$month"

    private fun manager(context: Context): NotificationManager =
        context.getSystemService(NotificationManager::class.java)

    private fun schedule(context: Context, alarm: NextAlarm?) {
        val next = listOfNotNull(alarm?.reminder, alarm?.other).minOrNull()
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
        val at = Digest.millis(next)
        if (next == alarm?.reminder) {
            // The strongest alarm there is: battery saving does not delay it.
            val open = OpenRequest.pendingIntent(context, "reminders")
            alarms.setAlarmClock(AlarmManager.AlarmClockInfo(at, open), fire)
        } else if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S || alarms.canScheduleExactAlarms()) {
            alarms.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, fire)
        } else {
            alarms.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, fire)
        }
    }

    private fun createChannels(context: Context) {
        fun channel(
            id: String,
            name: String,
            importance: Int = NotificationManager.IMPORTANCE_HIGH,
        ) =
            NotificationChannel(id, name, importance)
                .apply { enableVibration(true) }
        manager(context).createNotificationChannels(
            listOf(
                channel(CHANNEL_REMINDERS, "Recordatorios"),
                channel(CHANNEL_BILLS, "Pagos del mes"),
                channel(
                    CHANNEL_DIGEST,
                    "Resumen y tareas olvidadas",
                    NotificationManager.IMPORTANCE_DEFAULT,
                ),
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
