import Accelerate
import AVFoundation
import Speech

/// Runs on-device speech recognition on the camera's microphone buffers.
/// `append` is called on the capture queue, everything else on the main thread.
final class SpeechFollower: @unchecked Sendable {
    /// Called on the main thread with the current transcript.
    var onTranscript: ((String) -> Void)?

    private var recognizer: SFSpeechRecognizer?
    private var task: SFSpeechRecognitionTask?
    private var dictationTask: Task<Void, Never>?
    private var generation = 0
    private var lastTranscript = ""

    private let lock = NSLock()
    // Guarded by `lock`.
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var dictationInput: AsyncStream<AVAudioPCMBuffer>.Continuation?
    private var dictationEnded = false
    private var voice = VoiceActivity()
    private var speechSinceResult = 0.0
    private var speechSinceMatch = 0.0

    static func requestPermission() async -> Bool {
        await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { continuation.resume(returning: $0 == .authorized) }
        }
    }

    /// Returns why voice following can't work, or nil if it started.
    func start(language: String) -> String? {
        stop()
        guard SFSpeechRecognizer.authorizationStatus() == .authorized else { return "Speech recognition not allowed" }
        lock.withLock {
            voice = VoiceActivity()
            dictationEnded = false
            speechSinceResult = 0
            speechSinceMatch = 0
        }
        if language == IndonesianDictation.language {
            startDictation()
            return nil
        }
        guard let recognizer = SFSpeechRecognizer(locale: Locale(identifier: language)) else { return "Language not supported" }
        guard recognizer.supportsOnDeviceRecognition else { return "Language not available on device" }
        self.recognizer = recognizer
        beginTask()
        return nil
    }

    func stop() {
        generation += 1
        task?.cancel()
        task = nil
        recognizer = nil
        dictationTask?.cancel()
        dictationTask = nil
        lock.withLock {
            request = nil
            dictationInput?.finish()
            dictationInput = nil
        }
    }

    /// True when someone is talking but nothing useful comes back. Silence is not a stall:
    /// the text should wait while the speaker takes a breath.
    var isStalled: Bool {
        lock.withLock { dictationEnded || speechSinceResult > 3 || speechSinceMatch > 10 }
    }

    func noteMatch() {
        lock.withLock { speechSinceMatch = 0 }
    }

    func append(_ buffer: CMSampleBuffer) {
        lock.withLock {
            if let request {
                request.appendAudioSampleBuffer(buffer)
            } else if let dictationInput {
                if let copy = IndonesianDictation.copyAudio(buffer) { dictationInput.yield(copy) }
            } else {
                return
            }
            let duration = CMSampleBufferGetDuration(buffer).seconds
            if duration.isFinite, let level = buffer.decibels, voice.isSpeech(level: level, duration: duration) {
                speechSinceResult += duration
                speechSinceMatch += duration
            }
        }
    }

    private func startDictation() {
        let current = generation
        lastTranscript = ""
        let (audio, input) = AsyncStream<AVAudioPCMBuffer>.makeStream(bufferingPolicy: .bufferingNewest(64))
        lock.withLock { dictationInput = input }
        dictationTask = Task { [weak self] in
            do {
                try await IndonesianDictation.run(audio: audio) { [weak self] transcript in
                    DispatchQueue.main.async { [weak self] in
                        guard let self, self.generation == current else { return }
                        self.receive(transcript)
                    }
                }
            } catch {
                // A missing model or audio failure must not stop the recording.
            }
            guard !Task.isCancelled else { return }
            DispatchQueue.main.async { [weak self] in
                guard let self, self.generation == current else { return }
                self.lock.withLock {
                    self.dictationInput = nil
                    self.dictationEnded = true
                }
            }
        }
    }

    private func receive(_ transcript: String) {
        guard !transcript.isEmpty, transcript != lastTranscript else { return }
        lastTranscript = transcript
        lock.withLock { speechSinceResult = 0 }
        onTranscript?(transcript)
    }

    private func beginTask() {
        guard let recognizer else { return }
        generation += 1
        let current = generation
        lastTranscript = ""

        let request = SFSpeechAudioBufferRecognitionRequest()
        request.requiresOnDeviceRecognition = true
        request.shouldReportPartialResults = true
        request.taskHint = .dictation
        request.addsPunctuation = false
        lock.withLock { self.request = request }

        task = recognizer.recognitionTask(with: request) { [weak self] result, error in
            let transcript = result?.bestTranscription.formattedString
            let isOver = error != nil || result?.isFinal == true
            DispatchQueue.main.async {
                guard let self, self.generation == current else { return }
                if let transcript { self.receive(transcript) }
                // Tasks end by themselves after silence or an error, so start the next one.
                // If that keeps failing, `isStalled` turns true and scrolling falls back to fixed speed.
                if isOver {
                    DispatchQueue.main.asyncAfter(deadline: .now() + (error == nil ? 0 : 0.3)) {
                        if self.generation == current { self.beginTask() }
                    }
                }
            }
        }
    }
}

/// Tells speech from background noise by comparing the level with a slowly rising noise floor.
struct VoiceActivity {
    private var floor: Float = -50

    mutating func isSpeech(level: Float, duration: Double) -> Bool {
        floor = level < floor ? max(level, -80) : min(floor + Float(duration), -30)
        return level > max(floor + 10, -50)
    }
}

private extension CMSampleBuffer {
    /// Average level in dBFS, or nil for an unexpected audio format.
    var decibels: Float? {
        guard let format = formatDescription?.audioStreamBasicDescription, format.mFormatID == kAudioFormatLinearPCM else { return nil }
        let isFloat = format.mFormatFlags & kAudioFormatFlagIsFloat != 0
        return try? withAudioBufferList { list, _ -> Float? in
            guard let buffer = list.first, let data = buffer.mData else { return nil }
            var samples: [Float]
            if isFloat, format.mBitsPerChannel == 32 {
                let count = Int(buffer.mDataByteSize) / 4
                samples = Array(UnsafeBufferPointer(start: data.assumingMemoryBound(to: Float.self), count: count))
            } else if !isFloat, format.mBitsPerChannel == 16 {
                let count = Int(buffer.mDataByteSize) / 2
                let integers = UnsafeBufferPointer(start: data.assumingMemoryBound(to: Int16.self), count: count)
                samples = vDSP.divide(vDSP.integerToFloatingPoint(integers, floatingPointType: Float.self), 32768)
            } else {
                return nil
            }
            guard !samples.isEmpty else { return nil }
            return 20 * log10(max(vDSP.rootMeanSquare(samples), 1e-6))
        }
    }
}
