package fyi.dont4get

import java.time.DayOfWeek
import java.time.LocalDate
import java.time.LocalDateTime
import java.time.LocalTime
import java.time.YearMonth
import java.time.format.DateTimeFormatter

/** Calendar rules for reminders and monthly payment alerts. */
object ReminderTimes {
    private const val LATE_MINUTES = 2L
    private val stored = DateTimeFormatter.ofPattern("yyyy-MM-dd'T'HH:mm:ss")

    fun parse(text: String): LocalDateTime = LocalDateTime.parse(text, stored)

    fun format(time: LocalDateTime): String = time.format(stored)

    /**
     * First repetition after [now], or null when it does not repeat. [day] is the
     * day chosen by the user, so a reminder for the 31st returns to it after February.
     */
    fun next(due: LocalDateTime, repeat: String, day: Int, now: LocalDateTime): LocalDateTime? {
        var next = due
        while (!next.isAfter(now)) {
            next = when (repeat) {
                "daily" -> next.plusDays(1)
                "weekly" -> next.plusWeeks(1)
                "monthly" -> {
                    val month = YearMonth.from(next).plusMonths(1)
                    month.atDay(minOf(day, month.lengthOfMonth())).atTime(next.toLocalTime())
                }
                else -> return null
            }
        }
        return next
    }

    /** True when the phone was on at [expected] and the notification still did not go out. */
    fun wasMissed(expected: LocalDateTime, now: LocalDateTime, bootedAt: LocalDateTime): Boolean =
        expected.isBefore(now.minusMinutes(LATE_MINUTES)) && expected.isAfter(bootedAt)

    /** Alerts go out on the last day of a month and on days 1 and 2 of the next. */
    private fun isAlertDay(date: LocalDate): Boolean =
        date.dayOfMonth <= 2 || date.dayOfMonth == date.lengthOfMonth()

    fun nextBillAlert(now: LocalDateTime, time: LocalTime): LocalDateTime =
        generateSequence(now.toLocalDate()) { it.plusDays(1) }
            .filter(::isAlertDay)
            .map { it.atTime(time) }
            .first { it.isAfter(now) }

    fun lastBillAlert(now: LocalDateTime, time: LocalTime): LocalDateTime =
        generateSequence(now.toLocalDate()) { it.minusDays(1) }
            .filter(::isAlertDay)
            .map { it.atTime(time) }
            .first { !it.isAfter(now) }

    fun nextDigest(now: LocalDateTime, time: LocalTime, onMondays: Boolean): LocalDateTime =
        generateSequence(now.toLocalDate()) { it.plusDays(1) }
            .filter { !onMondays || it.dayOfWeek == DayOfWeek.MONDAY }
            .map { it.atTime(time) }
            .first { it.isAfter(now) }

    fun lastDigest(now: LocalDateTime, time: LocalTime, onMondays: Boolean): LocalDateTime =
        generateSequence(now.toLocalDate()) { it.minusDays(1) }
            .filter { !onMondays || it.dayOfWeek == DayOfWeek.MONDAY }
            .map { it.atTime(time) }
            .first { !it.isAfter(now) }

    /** Month whose payments an alert is about. */
    fun billMonth(alert: LocalDate): YearMonth {
        val month = YearMonth.from(alert)
        return if (alert.dayOfMonth <= 2) month.minusMonths(1) else month
    }

    fun billText(month: YearMonth, today: LocalDate): String {
        val due = month.plusMonths(1).atDay(1)
        return when {
            today == due -> "Vence hoy"
            today == due.minusDays(1) -> "Vence mañana"
            today.isBefore(due) -> "Vence el 1"
            else -> "Pago atrasado, vencio el 1"
        }
    }
}
