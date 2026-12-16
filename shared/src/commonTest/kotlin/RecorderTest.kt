package teleprompter

import kotlin.test.*

class RecorderTest {
    @Test fun recordButtonTransitions() {
        assertEquals(RecordAction.START, RecordingPhase.READY.action)
        assertEquals(RecordAction.CANCEL_COUNTDOWN, RecordingPhase.COUNTDOWN.action)
        assertEquals(RecordAction.STOP, RecordingPhase.RECORDING.action)
        for (phase in listOf(RecordingPhase.PREPARING, RecordingPhase.UNAVAILABLE,
                             RecordingPhase.SAVING, RecordingPhase.REVIEWING)) {
            assertEquals(RecordAction.NONE, phase.action)
        }
    }

    @Test fun countsDownOnlyWhenEnabled() {
        assertEquals(3, RecordingFlow.startDelay(true))
        assertEquals(0, RecordingFlow.startDelay(false))
    }

    @Test fun reviewOnlyAfterNormalForegroundStop() {
        assertTrue(RecordingFlow.shouldReview(true, true, false))
        assertFalse(RecordingFlow.shouldReview(false, true, false))
        assertFalse(RecordingFlow.shouldReview(true, false, false))
        assertFalse(RecordingFlow.shouldReview(true, true, true))
    }

    @Test fun fixedSpeedHoldsFirstLineThenUsesRemainingDistance() {
        val scroll = PromptMotion()
        scroll.leadIn = 30.0
        assertEquals(0.0, scroll.fixedStep(10.0, 120.0, 1.0))
        assertEquals(10.0, scroll.fixedStep(10.0, 120.0, 1.0))
        assertEquals(20.0, scroll.fixedStep(10.0, 120.0, 1.0))
    }

    @Test fun voiceEasingWorksInBothDirections() {
        val scroll = PromptMotion()
        val step = scroll.voiceStep(0.0, 100.0, 0.2)
        assertEquals(63.21205588, step, 0.000001)
        assertEquals(-step, scroll.voiceStep(100.0, 0.0, 0.2))
    }
}
