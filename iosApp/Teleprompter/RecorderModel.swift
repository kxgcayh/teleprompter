import TeleprompterCore
import AVFoundation
import Observation
import Photos
import UIKit

@MainActor @Observable
final class RecorderModel {
    enum Phase: Equatable {
        case preparing
        case unavailable(String)
        case ready
        case countdown(Int)
        case recording(since: Date)
        case saving
        case reviewing(TakeReview)

        var sharedPhase: RecordingPhase {
            switch self {
            case .preparing: .preparing
            case .unavailable: .unavailable
            case .ready: .ready
            case .countdown: .countdown
            case .recording: .recording
            case .saving: .saving
            case .reviewing: .reviewing
            }
        }
    }

    private(set) var phase = Phase.preparing
    private(set) var formatDescription = ""
    private(set) var cameraLocks: CameraLocks = []
    private(set) var isLocked = false
    private(set) var changingLock = false
    private(set) var isPaused = false
    /// Why the text scrolls at fixed speed although voice mode is on.
    private(set) var fallbackReason: String?
    private(set) var notice: String?
    var errorMessage: String?

    var scrollMode: ScrollMode {
        didSet { if oldValue != scrollMode, isRecording { beginScrolling() } }
    }
    var wordsPerMinute: Double

    @ObservationIgnored let camera = CameraEngine()
    @ObservationIgnored let prompt = PromptTextView()
    @ObservationIgnored private let follower = SpeechFollower()
    @ObservationIgnored private let matcher: ScriptMatcher
    @ObservationIgnored private var isDragging = false
    @ObservationIgnored private let motion = PromptMotion()
    /// Set when recognition can't run at all, as opposed to stalling for a while.
    @ObservationIgnored private var isVoiceUnavailable = false
    @ObservationIgnored private var countdownTask: Task<Void, Never>?

    private let language: String
    private let codec: VideoCodec

    var isRecording: Bool { if case .recording = phase { true } else { false } }
    var isBusy: Bool { isRecording || phase == .saving }

    init(text: String, scrollMode: ScrollMode, wordsPerMinute: Double, language: String, codec: VideoCodec) {
        self.scrollMode = scrollMode
        self.wordsPerMinute = wordsPerMinute
        self.language = language
        self.codec = codec
        matcher = ScriptMatcher(script: text)
        prompt.setScript(text, words: matcher.words)

        prompt.onTick = { [weak self] in self?.scroll(seconds: $0) }
        follower.onTranscript = { [weak self] transcript in
            MainActor.assumeIsolated { self?.follow(transcript) }
        }
        camera.onAudio = { [follower] in follower.append($0) }
        camera.onInterruption = { [weak self] in
            Task { @MainActor in await self?.stopForInterruption() }
        }
    }

    // MARK: Lifecycle

    func prepare(resolution: VideoResolution, frameRate: VideoFrameRate) async {
        // Ask for everything up front, so no permission dialog shows up after a take.
        let video = await AVCaptureDevice.requestAccess(for: .video)
        let audio = await AVCaptureDevice.requestAccess(for: .audio)
        _ = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
        _ = await SpeechFollower.requestPermission()
        guard video, audio else {
            phase = .unavailable("Allow camera and microphone access in Settings to record.")
            return
        }
        guard !Task.isCancelled else { return }
        do {
            let (format, locks) = try await camera.start(resolution: resolution, frameRate: frameRate)
            formatDescription = format + " · " + codec.label
            cameraLocks = locks
            // The screen may have been closed while the camera was starting.
            if Task.isCancelled { camera.stop() } else { phase = .ready }
        } catch {
            phase = .unavailable(error.localizedDescription)
        }
    }

    func close() {
        cancelCountdown()
        follower.stop()
        camera.stop()
    }

    func toggleCameraLock() async {
        guard !changingLock, !cameraLocks.isEmpty, phase == .ready || isRecording else { return }
        changingLock = true
        defer { changingLock = false }
        do {
            try await camera.setLocked(!isLocked)
            isLocked.toggle()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    // MARK: Recording

    var canTapRecord: Bool { phase.sharedPhase.action != .none }

    func recordButtonTapped(countdown: Bool) {
        switch phase.sharedPhase.action {
        case .start:
            countdownTask = Task { await start(countdown: countdown) }
        case .cancelCountdown:
            cancelCountdown()
        case .stop:
            Task { await stop(requestReview: true) }
        default:
            break
        }
    }

    private func start(countdown: Bool) async {
        notice = nil
        let delay = RecordingFlow.shared.startDelay(countdown: countdown)
        for second in stride(from: Int(delay), through: 1, by: -1) {
            phase = .countdown(second)
            try? await Task.sleep(for: .seconds(1))
            if Task.isCancelled { return }
        }
        // Also blocks a second tap while the file is being opened.
        phase = .preparing
        do {
            try await camera.startRecording(codec: codec)
            phase = .recording(since: .now)
            isPaused = false
            beginScrolling()
            // The app may have been left in the moment between the tap and the start.
            if UIApplication.shared.applicationState == .background { await stop() }
        } catch {
            phase = .ready
            errorMessage = error.localizedDescription
        }
    }

    private func cancelCountdown() {
        guard case .countdown = phase else { return }
        countdownTask?.cancel()
        phase = .ready
    }

    /// For leaving the app, phone calls and similar: keep what was recorded so far.
    func stopForInterruption() async {
        cancelCountdown()
        await stop()
    }

    private func stop(requestReview: Bool = false) async {
        guard isRecording else { return }
        phase = .saving
        follower.stop()
        fallbackReason = nil
        let background = UIApplication.shared.beginBackgroundTask()
        defer { UIApplication.shared.endBackgroundTask(background) }

        prompt.dimSpokenWords(through: -1)
        prompt.offset = 0
        guard let take = await camera.stopRecording() else {
            errorMessage = "Nothing was recorded."
            phase = .ready
            return
        }
        if let review = TakeReview(take: take, requested: requestReview,
                                   active: UIApplication.shared.applicationState == .active) {
            await camera.setReviewing(true)
            phase = .reviewing(review)
            return
        }

        // Save interruptions immediately, including playable fragments after a writer error.
        await save(take.url, droppedFrames: take.droppedFrames, writerError: take.error)
        phase = .ready
    }

    func finishReview(keep: Bool) async {
        guard case .reviewing(let review) = phase else { return }
        phase = .saving
        let background = UIApplication.shared.beginBackgroundTask()
        defer { UIApplication.shared.endBackgroundTask(background) }
        if keep {
            await save(review.url, droppedFrames: review.droppedFrames)
        } else {
            do {
                try review.delete()
                notice = "Take deleted"
            } catch {
                phase = .reviewing(review)
                errorMessage = "Could not delete the take. " + error.localizedDescription
                return
            }
        }
        await camera.setReviewing(false)
        phase = .ready
    }

    private func save(_ url: URL, droppedFrames: Int, writerError: Error? = nil) async {
        do {
            try await PhotoSaver.save(url)
            if let writerError {
                errorMessage = "Recording stopped early: \(writerError.localizedDescription) The part before that is in Photos."
            } else {
                notice = "Saved to Photos" + (droppedFrames > 0 ? " · \(droppedFrames) dropped frames" : "")
            }
        } catch {
            errorMessage = "Could not save to Photos: \(error.localizedDescription) The video is in the Files app, under On My iPhone > Teleprompter."
        }
    }

    // MARK: Scrolling

    func togglePause() {
        if isRecording { isPaused.toggle() }
    }

    /// Moves the text by hand. Scrolling waits until the finger is lifted.
    func drag(by distance: CGFloat) {
        guard phase != .saving else { return }
        prompt.dimSpokenWords(through: -1)
        isDragging = true
        prompt.offset -= distance
    }

    func endDrag() {
        guard isDragging else { return }
        isDragging = false
        // Also restarts recognition, so words heard earlier can't pull the text back.
        if isRecording { beginScrolling() }
    }

    /// Starts scrolling from what is on screen now, in the current mode.
    private func beginScrolling() {
        fallbackReason = nil
        isVoiceUnavailable = false
        motion.leadIn = 0
        prompt.dimSpokenWords(through: -1)
        switch scrollMode {
        case .fixed:
            follower.stop()
            // At the start, give time to read the first line before it moves away.
            if prompt.offset == 0 { motion.leadIn = prompt.lineHeight }
        case .voice:
            matcher.move(to: prompt.topWord - 1)
            if let problem = follower.start(language: language) {
                isVoiceUnavailable = true
                fallbackReason = problem
                if prompt.offset == 0 { motion.leadIn = prompt.lineHeight }
            }
        }
    }

    private func follow(_ transcript: String) {
        guard isRecording, !isPaused, !isDragging, scrollMode == .voice else { return }
        if matcher.advance(heard: transcript) {
            prompt.dimSpokenWords(through: matcher.position)
            follower.noteMatch()
            fallbackReason = nil
        }
    }

    private func scroll(seconds: Double) {
        guard isRecording, !isPaused, !isDragging else { return }
        if scrollMode == .voice, !isVoiceUnavailable, fallbackReason == nil, follower.isStalled {
            prompt.dimSpokenWords(through: -1)
            fallbackReason = "Voice not recognized"
        }
        if scrollMode == .fixed || fallbackReason != nil {
            prompt.offset += motion.fixedStep(pointsPerWord: prompt.pointsPerWord,
                                              wordsPerMinute: wordsPerMinute, seconds: seconds)
            // Keep the search area on the visible text, so following can pick up again.
            if scrollMode == .voice { matcher.move(to: prompt.topWord - 1) }
        } else {
            // The line with the next word to say goes to the top.
            let target = prompt.offset(ofWord: matcher.position + 1)
            prompt.offset += motion.voiceStep(offset: prompt.offset, target: target, seconds: seconds)
        }
    }
}

enum PhotoSaver {
    /// Moves the file into Photos. On failure it stays where it is.
    static func save(_ url: URL) async throws {
        try await PHPhotoLibrary.shared().performChanges {
            let options = PHAssetResourceCreationOptions()
            options.shouldMoveFile = true
            PHAssetCreationRequest.forAsset().addResource(with: .video, fileURL: url, options: options)
        }
        try? FileManager.default.removeItem(at: url)
    }
}
