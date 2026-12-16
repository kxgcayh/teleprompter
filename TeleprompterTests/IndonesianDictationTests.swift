import AVFoundation
import Testing
@testable import Teleprompter

struct IndonesianDictationTests {
    @Test func includesDownloadableIndonesianOnce() {
        let english = ["en-US"]
        let both = ["en-US", "id-ID"]
        #expect(IndonesianDictation.languages(legacy: english, supported: true).sorted() == both)
        #expect(IndonesianDictation.languages(legacy: both, supported: true).sorted() == both)
        #expect(IndonesianDictation.languages(legacy: english, supported: false) == english)
    }

    @Test func convertsSuccessiveCameraBuffersWithoutRepeatingSamples() throws {
        let input = try #require(AVAudioFormat(commonFormat: .pcmFormatInt16, sampleRate: 48000, channels: 1, interleaved: true))
        let output = try #require(AVAudioFormat(standardFormatWithSampleRate: 16000, channels: 1))
        let converter = DictationConverter(output: output)
        let chunk = try #require(AVAudioPCMBuffer(pcmFormat: input, frameCapacity: 480))
        chunk.frameLength = 480
        let samples = try #require(chunk.int16ChannelData?[0])
        samples.update(repeating: 8192, count: 480)
        var frames = 0
        for _ in 0..<100 {
            if let result = try converter.convert(chunk) {
                #expect(result.format == output)
                frames += Int(result.frameLength)
            }
        }
        #expect((15840...16000).contains(frames))
    }

    @Test func followsIndonesianAfterRestart() {
        var matcher = ScriptMatcher(script: "Selamat pagi semuanya. Hari ini saya ingin berbagi cerita tentang perjalanan saya ke pantai.")
        let started = matcher.advance(heard: "selamat pagi semuanya hari ini")
        #expect(started)
        #expect(matcher.position == 4)
        matcher.move(to: 8)
        let resumed = matcher.advance(heard: "tentang perjalanan saya ke pantai")
        #expect(resumed)
        #expect(matcher.position == matcher.words.count - 1)
    }
}
