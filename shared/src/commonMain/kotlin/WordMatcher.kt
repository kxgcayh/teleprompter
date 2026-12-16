package teleprompter

import kotlin.math.abs

/** Inputs are normalized tokens. Native text ranges stay with the renderer. */
class WordMatcher(words: List<String>) {
    private val words = words.toList()
    var position = -1
        private set

    fun move(index: Int) {
        position = index.coerceIn(-1, words.lastIndex)
    }

    fun advance(heard: List<String>): Boolean {
        if (heard.isEmpty() || words.isEmpty()) return false
        val match = bestMatch(heard.takeLast(8))
            ?: (if (heard.size > 5) bestMatch(heard.takeLast(5)) else null)
            ?: return false
        // Ignore small backward revisions in partial recognition results.
        if (match > position || match < position - 3) position = match
        return true
    }

    private fun bestMatch(tail: List<String>): Int? {
        val low = maxOf(0, position - 60)
        val high = minOf(words.size, position + 81)
        // Edit distance with a free start anywhere in the search window.
        var previous = DoubleArray(high - low + 1)
        var current = DoubleArray(previous.size)
        for ((row, spoken) in tail.withIndex()) {
            current[0] = row + 1.0
            for (column in 1..previous.lastIndex) {
                val substitution = previous[column - 1] + difference(spoken, words[low + column - 1])
                current[column] = minOf(substitution, previous[column] + 1, current[column - 1] + 1)
            }
            val swap = previous
            previous = current
            current = swap
        }

        var best: Int? = null
        var bestCost = Double.POSITIVE_INFINITY
        for (column in 1..previous.lastIndex) {
            val index = low + column - 1
            val distance = index - position
            val error = previous[column] / tail.size
            val accepted = when {
                tail.size <= 2 -> error < 0.2 && distance in 0..4
                distance in -3..15 -> error <= 0.45
                else -> tail.size >= 5 && error <= 0.15
            }
            val cost = error + 0.005 * abs(distance)
            if (accepted && cost < bestCost) {
                best = index
                bestCost = cost
            }
        }
        return best
    }

    private fun difference(a: String, b: String): Double = when {
        a == b -> 0.0
        minOf(a.length, b.length) >= 3 && (a.startsWith(b) || b.startsWith(a)) -> 0.3
        else -> 1.0
    }
}
