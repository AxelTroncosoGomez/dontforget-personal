package fyi.dont4get

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class ClockStateTest {
    @Test
    fun timerRunsPausesAndResumes() {
        val running = ClockState().startTimer(60_000, now = 1_000)
        assertEquals(50_000, running.remaining(11_000))
        val paused = running.pauseTimer(11_000)
        assertEquals(50_000, paused.remaining(999_000))
        assertFalse(paused.isActive)
        val resumed = paused.resumeTimer(100_000)
        assertEquals(40_000, resumed.remaining(110_000))
        assertTrue(resumed.isActive)
    }

    @Test
    fun timerRingsOnlyWhenDue() {
        val running = ClockState().startTimer(5_000, now = 0)
        assertEquals(ClockStatus.RUNNING, running.ringIfDue(4_999).timerStatus)
        val ringing = running.ringIfDue(5_000)
        assertEquals(ClockStatus.RINGING, ringing.timerStatus)
        assertTrue(ringing.isActive)
        val reset = ringing.resetTimer()
        assertFalse(reset.isActive)
        assertEquals(5_000, reset.timerTotal)
    }

    @Test
    fun ignoresEmptyTimer() {
        assertEquals(ClockStatus.IDLE, ClockState().startTimer(0, now = 0).timerStatus)
    }

    @Test
    fun stopwatchAccumulatesAcrossPauses() {
        val paused = ClockState().startStopwatch(1_000).pauseStopwatch(4_000)
        assertEquals(3_000, paused.elapsed(90_000))
        val resumed = paused.startStopwatch(10_000)
        assertEquals(5_000, resumed.elapsed(12_000))
        assertEquals(0, resumed.resetStopwatch().elapsed(12_000))
    }

    @Test
    fun formatsTime() {
        assertEquals("1:00", ClockState.format(59_001, roundUp = true))
        assertEquals("0:59", ClockState.format(59_999, roundUp = false))
        assertEquals("1:05:09", ClockState.format(3_909_000, roundUp = false))
    }
}
