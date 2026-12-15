import Testing
@testable import Teleprompter

struct ScriptMatcherTests {
    let script = """
    Hello everyone, and welcome back to my channel. Today I want to show you how I record videos with my phone.
    First, I write a short script. Then I place the phone at eye level and check the light in the room.
    After that I read the script out loud once, because it helps me find sentences that sound strange.
    Finally, I press record and talk to the camera as if it were a friend sitting across the table.
    """

    private func reading(_ spoken: String, from start: Int = -1) -> (matcher: ScriptMatcher, matched: Bool) {
        var matcher = ScriptMatcher(script: script)
        matcher.move(to: start)
        var matched = false
        let words = spoken.split(separator: " ")
        for count in 1...words.count {
            matched = matcher.advance(heard: words.prefix(count).joined(separator: " "))
        }
        return (matcher, matched)
    }

    private func word(_ matcher: ScriptMatcher) -> String { matcher.words[matcher.position].text }

    @Test func followsCleanReading() {
        let words = ScriptWord.split(script).map(\.text)
        var matcher = ScriptMatcher(script: script)
        for count in 1...words.count {
            let result = matcher.advance(heard: words.prefix(count).joined(separator: " "))
            #expect(result)
            #expect(matcher.position == count - 1)
        }
    }

    @Test func toleratesMisheardWords() {
        let result = reading("hello every one and welcome bag to my channel today I won to show you how I")
        #expect(result.matched)
        #expect(word(result.matcher) == "i")
        #expect(result.matcher.position == 15)
    }

    @Test func holdsDuringAdLib() {
        let start = 20
        let result = reading("by the way did anybody see that crazy football match yesterday evening", from: start)
        #expect(abs(result.matcher.position - start) <= 4)
        #expect(!result.matched)
    }

    @Test func catchesUpAfterSkippedSentence() {
        let result = reading("after that I read the script out loud once", from: 20)
        #expect(word(result.matcher) == "once")
    }

    @Test func goesBackWhenSentenceIsRestarted() {
        let result = reading("then I place the phone at eye level and check then I place the phone at eye level", from: 27)
        #expect(word(result.matcher) == "level")
    }

    @Test func survivesTranscriptReset() {
        var matcher = reading("hello everyone and welcome back").matcher
        let matched = matcher.advance(heard: "to")
        #expect(matched)
        #expect(word(matcher) == "to")
    }

    @Test func handlesEmptyScript() {
        var matcher = ScriptMatcher(script: " \n")
        let matched = matcher.advance(heard: "hello")
        #expect(!matched)
    }

    @Test func ignoresAccentsAndPunctuation() {
        #expect(ScriptWord.split("Café, DON’T stop!").map(\.text) == ["cafe", "dont", "stop"])
    }
}

struct CaptureFormatTests {
    let formats = [
        CaptureFormat(width: 1280, height: 720, minRate: 1, maxRate: 60, isStandard: true),
        CaptureFormat(width: 1920, height: 1080, minRate: 1, maxRate: 30, isStandard: true),
        CaptureFormat(width: 1920, height: 1080, minRate: 1, maxRate: 120, isStandard: true),
        CaptureFormat(width: 3840, height: 2160, minRate: 1, maxRate: 30, isStandard: true),
        CaptureFormat(width: 3840, height: 2160, minRate: 1, maxRate: 60, isStandard: false),
        CaptureFormat(width: 3840, height: 2160, minRate: 1, maxRate: 60, isStandard: true),
        CaptureFormat(width: 4032, height: 3024, minRate: 1, maxRate: 30, isStandard: true),
    ]

    @Test(arguments: [
        (VideoResolution.highest, VideoFrameRate.highest, 5, 60.0),
        (.uhd, .fps24, 3, 24),
        (.hd1080, .fps30, 1, 30),
        (.hd1080, .fps60, 2, 60),
        (.hd1080, .highest, 2, 120),
        (.hd720, .fps60, 0, 60),
    ])
    func choosesFormat(resolution: VideoResolution, frameRate: VideoFrameRate, index: Int, rate: Double) throws {
        let choice = try #require(CaptureFormat.choose(from: formats, resolution: resolution, frameRate: frameRate))
        #expect(choice.index == index)
        #expect(choice.rate == rate)
    }

    @Test func fallsBackToAvailableResolution() throws {
        let choice = try #require(CaptureFormat.choose(from: Array(formats[1...2]), resolution: .uhd, frameRate: .fps60))
        #expect(choice.index == 1)
    }
}

struct VoiceActivityTests {
    @Test func separatesSpeechFromRoomNoise() {
        var voice = VoiceActivity()
        for _ in 0..<200 {
            let noise = voice.isSpeech(level: -58, duration: 0.02)
            #expect(!noise)
        }
        let speech = voice.isSpeech(level: -25, duration: 0.02)
        #expect(speech)
        let pause = voice.isSpeech(level: -57, duration: 0.02)
        #expect(!pause)
    }
}
