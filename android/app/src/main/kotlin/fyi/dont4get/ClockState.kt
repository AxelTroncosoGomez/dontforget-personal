package fyi.dont4get

enum class ClockStatus { IDLE, RUNNING, PAUSED, RINGING }

/**
 * Pure state of the timer and the stopwatch. Every "now" is a monotonic
 * millisecond reading, so changing the phone's clock does not affect it.
 */
data class ClockState(
    val timerStatus: ClockStatus = ClockStatus.IDLE,
    val timerTotal: Long = 0,
    val timerEndsAt: Long = 0,
    val timerLeft: Long = 0,
    val stopwatchStatus: ClockStatus = ClockStatus.IDLE,
    val stopwatchStartedAt: Long = 0,
    val stopwatchElapsed: Long = 0,
) {
    val isActive: Boolean
        get() = timerStatus == ClockStatus.RUNNING ||
            timerStatus == ClockStatus.RINGING ||
            stopwatchStatus == ClockStatus.RUNNING

    fun remaining(now: Long): Long = when (timerStatus) {
        ClockStatus.RUNNING -> (timerEndsAt - now).coerceAtLeast(0)
        ClockStatus.PAUSED -> timerLeft
        else -> 0
    }

    fun elapsed(now: Long): Long = when (stopwatchStatus) {
        ClockStatus.RUNNING -> stopwatchElapsed + (now - stopwatchStartedAt).coerceAtLeast(0)
        else -> stopwatchElapsed
    }

    fun startTimer(total: Long, now: Long): ClockState =
        if (total <= 0) {
            this
        } else {
            copy(
                timerStatus = ClockStatus.RUNNING,
                timerTotal = total,
                timerEndsAt = now + total,
                timerLeft = 0,
            )
        }

    fun pauseTimer(now: Long): ClockState =
        if (timerStatus != ClockStatus.RUNNING || remaining(now) == 0L) {
            this
        } else {
            copy(timerStatus = ClockStatus.PAUSED, timerLeft = remaining(now))
        }

    fun resumeTimer(now: Long): ClockState =
        if (timerStatus != ClockStatus.PAUSED) {
            this
        } else {
            copy(timerStatus = ClockStatus.RUNNING, timerEndsAt = now + timerLeft, timerLeft = 0)
        }

    fun resetTimer(): ClockState =
        copy(timerStatus = ClockStatus.IDLE, timerEndsAt = 0, timerLeft = 0)

    fun ringIfDue(now: Long): ClockState =
        if (timerStatus == ClockStatus.RUNNING && now >= timerEndsAt) {
            copy(timerStatus = ClockStatus.RINGING)
        } else {
            this
        }

    fun startStopwatch(now: Long): ClockState =
        if (stopwatchStatus == ClockStatus.RUNNING) {
            this
        } else {
            copy(stopwatchStatus = ClockStatus.RUNNING, stopwatchStartedAt = now)
        }

    fun pauseStopwatch(now: Long): ClockState =
        if (stopwatchStatus != ClockStatus.RUNNING) {
            this
        } else {
            copy(stopwatchStatus = ClockStatus.PAUSED, stopwatchElapsed = elapsed(now))
        }

    fun resetStopwatch(): ClockState =
        copy(stopwatchStatus = ClockStatus.IDLE, stopwatchStartedAt = 0, stopwatchElapsed = 0)

    companion object {
        /** Rounds up when counting down so the timer shows 0:00 only at the end. */
        fun format(millis: Long, roundUp: Boolean): String {
            val seconds = if (roundUp) (millis + 999) / 1000 else millis / 1000
            val hours = seconds / 3600
            val minutes = seconds / 60 % 60
            val rest = (seconds % 60).toString().padStart(2, '0')
            return if (hours > 0) {
                "$hours:${minutes.toString().padStart(2, '0')}:$rest"
            } else {
                "$minutes:$rest"
            }
        }
    }
}
