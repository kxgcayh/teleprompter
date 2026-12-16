import AVFoundation
import Speech

enum IndonesianDictation {
    static let language = "id-ID"

    static func languages(legacy: [String], supported: Bool) -> [String] {
        var choices = Set(legacy)
        if supported { choices.insert(language) }
        return Array(choices)
    }

    static func module() -> DictationTranscriber {
        DictationTranscriber(locale: Locale(identifier: language), preset: .progressiveLongDictation)
    }

    static func install() async throws {
        let modules = [module()]
        if let request = try await AssetInventory.assetInstallationRequest(supporting: modules) {
            try await request.downloadAndInstall()
        }
        guard await AssetInventory.status(forModules: modules) == .installed else {
            throw DictationError.unavailable
        }
    }

    static func run(audio: AsyncStream<AVAudioPCMBuffer>, report: @escaping @Sendable (String) -> Void) async throws {
        let transcriber = module()
        guard await AssetInventory.status(forModules: [transcriber]) == .installed,
              let format = await SpeechAnalyzer.bestAvailableAudioFormat(compatibleWith: [transcriber]) else {
            throw DictationError.unavailable
        }
        try Task.checkCancellation()
        let analyzer = SpeechAnalyzer(modules: [transcriber])
        let converter = DictationConverter(output: format)
        let inputs = audio.compactMap { buffer in
            try converter.convert(buffer).map { AnalyzerInput(buffer: $0) }
        }
        try await withTaskCancellationHandler {
            try await analyzer.start(inputSequence: inputs)
            for try await result in transcriber.results {
                try Task.checkCancellation()
                report(String(result.text.characters))
            }
        } onCancel: {
            Task { await analyzer.cancelAndFinishNow() }
        }
    }

    // Copy only the audio samples. Holding camera buffers while the model starts can stall capture.
    static func copyAudio(_ sample: CMSampleBuffer) -> AVAudioPCMBuffer? {
        guard let description = sample.formatDescription, sample.numSamples > 0 else { return nil }
        let format = AVAudioFormat(cmAudioFormatDescription: description)
        let count = AVAudioFrameCount(sample.numSamples)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: count) else { return nil }
        buffer.frameLength = count
        guard CMSampleBufferCopyPCMDataIntoAudioBufferList(sample, at: 0, frameCount: Int32(count),
                                                          into: buffer.mutableAudioBufferList) == noErr else { return nil }
        return buffer
    }
}

private enum DictationError: Error { case unavailable, conversion }

// Only the analyzer's sequential input iterator uses this resampler.
final class DictationConverter: @unchecked Sendable {
    private let output: AVAudioFormat
    private var converter: AVAudioConverter?

    init(output: AVAudioFormat) { self.output = output }

    func convert(_ input: AVAudioPCMBuffer) throws -> AVAudioPCMBuffer? {
        if input.format == output { return input }
        if converter?.inputFormat != input.format {
            converter = AVAudioConverter(from: input.format, to: output)
            converter?.primeMethod = .none
        }
        let frames = ceil(Double(input.frameLength) * output.sampleRate / input.format.sampleRate)
        guard let converter, let result = AVAudioPCMBuffer(pcmFormat: output, frameCapacity: AVAudioFrameCount(frames)) else {
            throw DictationError.conversion
        }
        var supplied = false
        var error: NSError?
        let status = converter.convert(to: result, error: &error) { _, state in
            if supplied {
                state.pointee = .noDataNow
                return nil
            }
            supplied = true
            state.pointee = .haveData
            return input
        }
        if let error { throw error }
        guard status != .error else { throw DictationError.conversion }
        return result.frameLength == 0 ? nil : result
    }
}
