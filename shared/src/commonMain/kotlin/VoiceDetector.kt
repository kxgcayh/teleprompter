package teleprompter

/** One detector per listening session, fed decibel levels in capture order. */
class VoiceDetector {
    private var floor = -50f

    fun isSpeech(level: Float, duration: Double): Boolean {
        floor = if (level < floor) maxOf(level, -80f) else minOf(floor + duration.toFloat(), -30f)
        return level > maxOf(floor + 10f, -50f)
    }
}
