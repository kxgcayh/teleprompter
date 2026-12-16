package teleprompter

import kotlin.math.exp

enum class RecordAction { START, CANCEL_COUNTDOWN, STOP, NONE }

enum class RecordingPhase(val action: RecordAction = RecordAction.NONE) {
    PREPARING, UNAVAILABLE, READY(RecordAction.START), COUNTDOWN(RecordAction.CANCEL_COUNTDOWN),
    RECORDING(RecordAction.STOP), SAVING, REVIEWING
}

object RecordingFlow {
    fun startDelay(countdown: Boolean): Int = if (countdown) 3 else 0

    fun shouldReview(requested: Boolean, active: Boolean, writerFailed: Boolean): Boolean =
        requested && active && !writerFailed
}

class PromptMotion {
    var leadIn = 0.0

    fun fixedStep(pointsPerWord: Double, wordsPerMinute: Double, seconds: Double): Double {
        val distance = pointsPerWord * wordsPerMinute / 60 * seconds
        val held = minOf(leadIn, distance)
        leadIn -= held
        return distance - held
    }

    fun voiceStep(offset: Double, target: Double, seconds: Double): Double =
        (target - offset) * (1 - exp(-5 * seconds))
}
