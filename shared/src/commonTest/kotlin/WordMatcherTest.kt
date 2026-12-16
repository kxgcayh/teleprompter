package teleprompter

import kotlin.test.*

class WordMatcherTest {
    private val words = """
        Hello everyone, and welcome back to my channel. Today I want to show you how I record videos with my phone.
        First, I write a short script. Then I place the phone at eye level and check the light in the room.
        After that I read the script out loud once, because it helps me find sentences that sound strange.
        Finally, I press record and talk to the camera as if it were a friend sitting across the table.
    """.trimIndent().lowercase().split(Regex("[^a-z]+")).filter { it.isNotEmpty() }
    private val matcher = WordMatcher(words)

    private fun read(text: String, start: Int = -1): Boolean {
        matcher.move(start)
        val heard = text.lowercase().split(" ")
        return heard.indices.map { matcher.advance(heard.take(it + 1)) }.last()
    }

    @Test fun followsCleanReading() {
        for (i in words.indices) {
            assertTrue(matcher.advance(words.take(i + 1)))
            assertEquals(i, matcher.position)
        }
    }

    @Test fun toleratesMisheardWords() {
        assertTrue(read("hello every one and welcome bag to my channel today I won to show you how I"))
        assertEquals(15, matcher.position)
    }

    @Test fun holdsDuringAdLib() {
        assertFalse(read("by the way did anybody see that crazy football match yesterday evening", 20))
        assertTrue(matcher.position in 16..24)
    }

    @Test fun catchesUpAfterSkippedSentence() {
        assertTrue(read("after that I read the script out loud once", 20))
        assertEquals("once", words[matcher.position])
    }

    @Test fun goesBackWhenSentenceIsRestarted() {
        assertTrue(read("then I place the phone at eye level and check then I place the phone at eye level", 27))
        assertEquals("level", words[matcher.position])
    }

    @Test fun survivesTranscriptReset() {
        read("hello everyone and welcome back")
        assertTrue(matcher.advance(listOf("to")))
        assertEquals("to", words[matcher.position])
    }

    @Test fun handlesEmptyScriptAndDragging() {
        assertFalse(WordMatcher(emptyList()).advance(listOf("hello")))
        matcher.move(999)
        assertEquals(words.lastIndex, matcher.position)
        matcher.move(-10)
        assertEquals(-1, matcher.position)
        assertFalse(matcher.advance(emptyList()))
    }
}
