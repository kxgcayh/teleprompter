package teleprompter

import kotlin.test.Test
import kotlin.test.assertFalse
import kotlin.test.assertTrue

class VoiceActivityTest {
    @Test fun separatesSpeechFromRoomNoise() {
        val voice = VoiceDetector()
        repeat(200) { assertFalse(voice.isSpeech(-58f, 0.02)) }
        assertTrue(voice.isSpeech(-25f, 0.02))
        assertFalse(voice.isSpeech(-57f, 0.02))
    }
}
