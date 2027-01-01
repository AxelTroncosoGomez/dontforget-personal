package fyi.dont4get

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import java.time.LocalDate
import java.time.LocalDateTime
import java.time.LocalTime
import java.time.YearMonth

class ReminderTimesTest {
    private fun at(text: String) = LocalDateTime.parse(text)
    private val ten = LocalTime.of(10, 0)

    @Test
    fun repeatsAfterNowSkippingMissedOnes() {
        val due = at("2026-12-28T09:00")
        val now = at("2026-12-31T12:00")
        assertNull(ReminderTimes.next(due, "none", 28, now))
        assertEquals(at("2027-01-01T09:00"), ReminderTimes.next(due, "daily", 28, now))
        assertEquals(at("2027-01-04T09:00"), ReminderTimes.next(due, "weekly", 28, now))
        assertEquals(at("2027-01-28T09:00"), ReminderTimes.next(due, "monthly", 28, now))
    }

    @Test
    fun monthlyOnThe31stReturnsAfterFebruary() {
        val february = ReminderTimes.next(at("2027-01-31T09:00"), "monthly", 31, at("2027-01-31T09:00"))
        assertEquals(at("2027-02-28T09:00"), february)
        assertEquals(at("2027-03-31T09:00"), ReminderTimes.next(february!!, "monthly", 31, february))
    }

    @Test
    fun billAlertsFallOnTheThreeDays() {
        assertEquals(at("2026-12-31T10:00"), ReminderTimes.nextBillAlert(at("2026-12-15T08:00"), ten))
        assertEquals(at("2027-01-01T10:00"), ReminderTimes.nextBillAlert(at("2026-12-31T10:00"), ten))
        assertEquals(at("2027-01-31T10:00"), ReminderTimes.nextBillAlert(at("2027-01-02T10:00"), ten))
        assertEquals(at("2027-01-02T10:00"), ReminderTimes.lastBillAlert(at("2027-01-20T08:00"), ten))
        assertEquals(YearMonth.of(2026, 12), ReminderTimes.billMonth(LocalDate.of(2026, 12, 31)))
        assertEquals(YearMonth.of(2026, 12), ReminderTimes.billMonth(LocalDate.of(2027, 1, 2)))
    }

    @Test
    fun aReminderIsMissedOnlyIfThePhoneWasOn() {
        val now = at("2026-12-31T12:00")
        val boot = at("2026-12-31T08:00")
        assertTrue(ReminderTimes.wasMissed(at("2026-12-31T11:00"), now, boot))
        assertFalse(ReminderTimes.wasMissed(at("2026-12-31T11:59"), now, boot))
        assertFalse(ReminderTimes.wasMissed(at("2026-12-31T07:00"), now, boot))
    }

    @Test
    fun billTextDependsOnToday() {
        val december = YearMonth.of(2026, 12)
        assertEquals("Vence mañana", ReminderTimes.billText(december, LocalDate.of(2026, 12, 31)))
        assertEquals("Vence hoy", ReminderTimes.billText(december, LocalDate.of(2027, 1, 1)))
        assertEquals(
            "Pago atrasado, vencio el 1",
            ReminderTimes.billText(december, LocalDate.of(2027, 1, 2)),
        )
    }
}
