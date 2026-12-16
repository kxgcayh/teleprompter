package teleprompter

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNull

class FormatSelectionTest {
    private val formats = listOf(
        VideoFormat(1280, 720, 1.0, 60.0, true),
        VideoFormat(1920, 1080, 1.0, 30.0, true),
        VideoFormat(1920, 1080, 1.0, 120.0, true),
        VideoFormat(3840, 2160, 1.0, 30.0, true),
        VideoFormat(3840, 2160, 1.0, 60.0, false),
        VideoFormat(3840, 2160, 1.0, 60.0, true),
        VideoFormat(4032, 3024, 1.0, 30.0, true)
    )

    @Test fun choosesResolutionThenRate() {
        fun check(height: Long, fps: Double, index: Int, rate: Double) {
            assertEquals(FormatChoice(index, rate), FormatSelection.choose(formats, height, fps))
        }
        check(Long.MAX_VALUE, Double.MAX_VALUE, 5, 60.0)
        check(2160, 24.0, 3, 24.0)
        check(1080, 30.0, 1, 30.0)
        check(1080, 60.0, 2, 60.0)
        check(1080, Double.MAX_VALUE, 2, 120.0)
        check(720, 60.0, 0, 60.0)
    }

    @Test fun fallsBackToAvailableResolution() {
        val hd = formats.subList(1, 3)
        assertEquals(FormatChoice(1, 60.0), FormatSelection.choose(hd, 2160, 60.0))
        assertNull(FormatSelection.choose(formats.takeLast(1), 2160, 60.0))
    }
}
