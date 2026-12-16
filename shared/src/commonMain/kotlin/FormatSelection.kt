package teleprompter

import kotlin.math.abs

class VideoFormat(val width: Long, val height: Long, val minRate: Double, val maxRate: Double, val standard: Boolean)
data class FormatChoice(val index: Int, val rate: Double)

object FormatSelection {
    fun choose(formats: List<VideoFormat>, maxHeight: Long, target: Double): FormatChoice? {
        val wide = formats.indices.filter { formats[it].width * 9 == formats[it].height * 16 }
        val heights = wide.map { formats[it].height }
        val height = heights.filter { it <= maxHeight }.maxOrNull() ?: heights.minOrNull() ?: return null

        fun rate(i: Int) = target.coerceIn(formats[i].minRate, formats[i].maxRate)
        // At Double.MAX_VALUE the differences round to a tie. Prefer the higher actual rate.
        val best = wide.filter { formats[it].height == height }.minWith(
            compareBy<Int> { abs(rate(it) - target) }
                .thenByDescending { rate(it) }
                .thenByDescending { formats[it].standard }
                .thenBy { formats[it].maxRate }
        )
        return FormatChoice(best, rate(best))
    }
}
