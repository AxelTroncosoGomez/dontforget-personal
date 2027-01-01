package fyi.dont4get

import android.database.sqlite.SQLiteDatabase
import java.time.LocalDate
import java.time.LocalDateTime
import java.time.YearMonth
import java.time.ZoneId
import java.util.Locale

/** Reads what the summary and the forgotten task notifications say. */
object Digest {
    private const val STALE_DAYS = 5L
    private const val COOLDOWN_DAYS = 7L
    private const val MAX_TASKS = 5

    fun millis(time: LocalDateTime): Long =
        time.atZone(ZoneId.systemDefault()).toInstant().toEpochMilli()

    /** High priority tasks without changes, unless the user was asked recently. */
    fun forgottenTasks(db: SQLiteDatabase, now: LocalDateTime): Map<Long, String> = db.rawQuery(
        "SELECT id, title FROM todos WHERE completed = 0 AND priority = 'high' " +
            "AND updated_at <= ? AND (reminded_at IS NULL OR reminded_at <= ?) " +
            "ORDER BY updated_at LIMIT $MAX_TASKS",
        arrayOf(
            "${millis(now.minusDays(STALE_DAYS))}",
            "${millis(now.minusDays(COOLDOWN_DAYS))}",
        ),
    ).use { row ->
        buildMap {
            while (row.moveToNext()) put(row.getLong(0), row.getString(1))
        }
    }

    /** Null when there is nothing to tell. */
    fun summary(
        db: SQLiteDatabase,
        today: LocalDate,
        weekly: Boolean,
        unpaid: (YearMonth) -> Int,
    ): String? {
        val doing = number(db, "SELECT COUNT(*) FROM todos WHERE completed = 0 AND started = 1")
        val pending = number(db, "SELECT COUNT(*) FROM todos WHERE completed = 0 AND started = 0")
        val reminders = number(
            db,
            "SELECT COUNT(*) FROM reminders WHERE state = 'pending' AND substr(due, 1, 10) = ?",
            "$today",
        )
        val from = today.minusDays(if (weekly) 7 else 1)
        val spent = number(
            db,
            "SELECT COALESCE(SUM(i.cost), 0) FROM expense_items i " +
                "JOIN expenses e ON e.id = i.expense_id WHERE e.date >= ? AND e.date < ?",
            "$from",
            "$today",
        )
        val (late, due) = unpaidBills(db, today, unpaid)
        return listOfNotNull(
            count(reminders, "recordatorio hoy", "recordatorios hoy"),
            count(doing, "tarea en curso", "tareas en curso"),
            count(pending, "tarea por hacer", "tareas por hacer"),
            count(late, "pago atrasado", "pagos atrasados"),
            count(due, "pago pendiente", "pagos pendientes"),
            count(chargesToConfirm(db, today), "cobro por confirmar", "cobros por confirmar"),
            if (spent > 0) {
                "Compras de ${if (weekly) "los ultimos 7 dias" else "ayer"}: ${formatClp(spent)}"
            } else {
                null
            },
        ).joinToString("\n").ifEmpty { null }
    }

    /** Overdue bills and the ones still on time. A bill is due on day 1 of the next month. */
    private fun unpaidBills(
        db: SQLiteDatabase,
        today: LocalDate,
        unpaid: (YearMonth) -> Int,
    ): Pair<Long, Long> {
        val first = db.rawQuery("SELECT MIN(since) FROM bills WHERE active = 1", null)
            .use { if (it.moveToFirst()) it.getString(0) else null } ?: return 0L to 0L
        val current = YearMonth.from(today)
        val (late, due) = generateSequence(YearMonth.parse(first)) { it.plusMonths(1) }
            .takeWhile { !it.isAfter(current) }
            .partition { today.isAfter(it.plusMonths(1).atDay(1)) }
        return late.sumOf(unpaid).toLong() to due.sumOf(unpaid).toLong()
    }

    /** Subscriptions already charged that the user has not registered. */
    private fun chargesToConfirm(db: SQLiteDatabase, today: LocalDate): Long {
        if (db.version < Reminders.SUBSCRIPTIONS_SCHEMA) {
            return 0
        }
        val paid = db.rawQuery("SELECT bill_id, month FROM bill_payments WHERE paid = 1", null)
            .use { row ->
                buildSet { while (row.moveToNext()) add(row.getLong(0) to row.getString(1)) }
            }
        return db.rawQuery(
            "SELECT id, since, charge_day FROM bills WHERE active = 1 AND kind = 'subscription'",
            null,
        ).use { row ->
            var count = 0L
            while (row.moveToNext()) {
                count += generateSequence(YearMonth.parse(row.getString(1))) { it.plusMonths(1) }
                    .takeWhile { !it.isAfter(YearMonth.from(today)) }
                    .count {
                        val day = it.atDay(minOf(row.getInt(2), it.lengthOfMonth()))
                        !day.isAfter(today) && (row.getLong(0) to "$it") !in paid
                    }
            }
            count
        }
    }

    fun formatClp(amount: Long): String = "$" + "%,d".format(Locale.US, amount).replace(',', ' ')

    private fun count(value: Long, one: String, many: String): String? = when (value) {
        0L -> null
        1L -> "1 $one"
        else -> "$value $many"
    }

    private fun number(db: SQLiteDatabase, query: String, vararg args: String): Long =
        db.rawQuery(query, args).use { it.moveToFirst(); it.getLong(0) }
}
