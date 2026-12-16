import AVFoundation

struct CameraError: LocalizedError {
    let errorDescription: String?
    init(_ message: String) { errorDescription = message }
}

struct FinishedRecording {
    let url: URL
    let droppedFrames: Int
    let error: Error?
}

struct CameraLocks: OptionSet, Sendable {
    let rawValue: Int
    static let exposure = CameraLocks(rawValue: 1)
    static let focus = CameraLocks(rawValue: 2)

    var label: String {
        switch self {
        case [.exposure, .focus]: "Exposure and focus"
        case .exposure: "Exposure"
        case .focus: "Focus"
        default: ""
        }
    }
}

/// Front camera and microphone capture, written to disk with AVAssetWriter.
/// Session setup runs on `sessionQueue`; everything about the writer runs on `captureQueue`.
final class CameraEngine: NSObject, @unchecked Sendable {
    let session = AVCaptureSession()

    /// Called on the capture queue with every microphone buffer.
    var onAudio: ((CMSampleBuffer) -> Void)?
    /// Called on any queue when recording can't continue.
    var onInterruption: (() -> Void)?

    private let sessionQueue = DispatchQueue(label: "camera.session")
    private let captureQueue = DispatchQueue(label: "camera.capture", qos: .userInitiated)
    private let videoOutput = AVCaptureVideoDataOutput()
    private let audioOutput = AVCaptureAudioDataOutput()
    private var isActive = false
    private var videoDevice: AVCaptureDevice?
    private var locks: CameraLocks = []
    private var observers: [NSObjectProtocol] = []

    private final class Recording {
        let writer: AVAssetWriter
        let video: AVAssetWriterInput
        let audio: AVAssetWriterInput
        var hasStarted = false
        var hasFailed = false
        var droppedFrames = 0

        init(writer: AVAssetWriter, video: AVAssetWriterInput, audio: AVAssetWriterInput) {
            self.writer = writer
            self.video = video
            self.audio = audio
        }
    }
    private var recording: Recording?

    // MARK: Session

    /// Sets up and starts the camera. Returns a short description of the format in use.
    func start(resolution: VideoResolution, frameRate: VideoFrameRate) async throws -> (String, CameraLocks) {
        try await withCheckedThrowingContinuation { continuation in
            sessionQueue.async {
                continuation.resume(with: Result {
                    let description = try self.configure(resolution: resolution, frameRate: frameRate)
                    self.isActive = true
                    self.session.startRunning()
                    return (description, self.locks)
                })
            }
        }
    }

    func stop() {
        sessionQueue.async {
            self.isActive = false
            self.session.stopRunning()
            try? self.applyLock(false)
            self.videoDevice = nil
            self.observers.forEach(NotificationCenter.default.removeObserver)
            self.observers = []
        }
    }

    func setReviewing(_ reviewing: Bool) async {
        await withCheckedContinuation { continuation in
            sessionQueue.async {
                self.isActive = !reviewing
                if reviewing {
                    self.session.stopRunning()
                } else if self.videoDevice != nil {
                    self.session.startRunning()
                }
                continuation.resume()
            }
        }
    }

    func setLocked(_ locked: Bool) async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            sessionQueue.async {
                continuation.resume(with: Result { try self.applyLock(locked) })
            }
        }
    }

    private func applyLock(_ locked: Bool) throws {
        guard let camera = videoDevice, !locks.isEmpty else { return }
        try camera.lockForConfiguration()
        defer { camera.unlockForConfiguration() }
        if locks.contains(.exposure) {
            camera.exposureMode = locked ? .locked : .continuousAutoExposure
        }
        if locks.contains(.focus) {
            camera.focusMode = locked ? .locked : .continuousAutoFocus
        }
    }

    private func configure(resolution: VideoResolution, frameRate: VideoFrameRate) throws -> String {
        guard let camera = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .front) else {
            throw CameraError("No front camera found.")
        }
        guard let microphone = AVCaptureDevice.default(for: .audio) else {
            throw CameraError("No microphone found.")
        }

        session.beginConfiguration()
        defer { session.commitConfiguration() }
        session.inputs.forEach(session.removeInput)
        session.outputs.forEach(session.removeOutput)
        session.sessionPreset = .inputPriority
        session.automaticallyConfiguresCaptureDeviceForWideColor = false

        for input in [try AVCaptureDeviceInput(device: camera), try AVCaptureDeviceInput(device: microphone)] {
            guard session.canAddInput(input) else { throw CameraError("The camera or microphone is not available.") }
            session.addInput(input)
        }
        // Late frames should be recorded, not thrown away.
        videoOutput.alwaysDiscardsLateVideoFrames = false
        videoOutput.setSampleBufferDelegate(self, queue: captureQueue)
        audioOutput.setSampleBufferDelegate(self, queue: captureQueue)
        for output in [videoOutput, audioOutput] {
            guard session.canAddOutput(output) else { throw CameraError("The camera can't be used for recording.") }
            session.addOutput(output)
        }

        let formats = camera.formats
        guard let choice = CaptureFormat.choose(from: formats.map(CaptureFormat.init), resolution: resolution, frameRate: frameRate) else {
            throw CameraError("The front camera has no usable video format.")
        }
        let format = formats[choice.index]
        // Use the camera's own duration when there is one; 1/rate may round outside the allowed range.
        let frameDuration = format.videoSupportedFrameRateRanges.first { $0.maxFrameRate == choice.rate }?.minFrameDuration
            ?? CMTime(value: 1, timescale: CMTimeScale(choice.rate.rounded()))
        try camera.lockForConfiguration()
        camera.activeFormat = format
        if format.supportedColorSpaces.contains(.sRGB) { camera.activeColorSpace = .sRGB }
        camera.activeVideoMinFrameDuration = frameDuration
        camera.activeVideoMaxFrameDuration = frameDuration
        camera.unlockForConfiguration()
        videoDevice = camera
        locks = []
        if camera.isExposureModeSupported(.locked), camera.isExposureModeSupported(.continuousAutoExposure) {
            locks.insert(.exposure)
        }
        if camera.isFocusModeSupported(.locked), camera.isFocusModeSupported(.continuousAutoFocus) {
            locks.insert(.focus)
        }
        try applyLock(false)

        // Upright portrait frames, not mirrored: the video shows what other people see.
        if let connection = videoOutput.connection(with: .video) {
            if connection.isVideoRotationAngleSupported(90) { connection.videoRotationAngle = 90 }
            if connection.isVideoMirroringSupported {
                connection.automaticallyAdjustsVideoMirroring = false
                connection.isVideoMirrored = false
            }
        }

        observeSession()
        let height = CaptureFormat(format).height
        return "\(height == 2160 ? "4K" : "\(height)p") · \(Int(choice.rate.rounded())) fps"
    }

    private func observeSession() {
        guard observers.isEmpty else { return }
        let center = NotificationCenter.default
        observers = [
            center.addObserver(forName: AVCaptureSession.wasInterruptedNotification, object: session, queue: nil) { [weak self] _ in
                self?.onInterruption?()
            },
            center.addObserver(forName: AVCaptureSession.runtimeErrorNotification, object: session, queue: nil) { [weak self] _ in
                guard let self else { return }
                onInterruption?()
                sessionQueue.async {
                    if self.isActive, !self.session.isRunning { self.session.startRunning() }
                }
            },
        ]
    }

    // MARK: Recording

    func startRecording(codec: VideoCodec) async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            captureQueue.async {
                continuation.resume(with: Result { self.recording = try self.makeRecording(codec: codec) })
            }
        }
    }

    private func makeRecording(codec: VideoCodec) throws -> Recording {
        guard recording == nil else { throw CameraError("Already recording.") }
        // Documents, not tmp: if saving to Photos fails, the video can still be found in the Files app.
        let name = "Take \(Date.now.formatted(.verbatim("\(year: .defaultDigits)-\(month: .twoDigits)-\(day: .twoDigits) \(hour: .twoDigits(clock: .twentyFourHour, hourCycle: .zeroBased)).\(minute: .twoDigits).\(second: .twoDigits)", timeZone: .current, calendar: .init(identifier: .gregorian)))).mov"
        let writer = try AVAssetWriter(outputURL: .documentsDirectory.appending(path: name), fileType: .mov)
        // Keeps the file playable up to the last fragment if the app is killed mid-take.
        writer.movieFragmentInterval = CMTime(value: 5, timescale: 1)

        let wanted: AVVideoCodecType = codec == .hevc ? .hevc : .h264
        guard videoOutput.availableVideoCodecTypesForAssetWriter(writingTo: .mov).contains(wanted),
              let videoSettings = videoOutput.recommendedVideoSettings(forVideoCodecType: wanted, assetWriterOutputFileType: .mov)
        else { throw CameraError("\(codec.label) is not available for this camera format.") }
        let video = AVAssetWriterInput(mediaType: .video, outputSettings: videoSettings)
        let audio = AVAssetWriterInput(mediaType: .audio, outputSettings: audioOutput.recommendedAudioSettingsForAssetWriter(writingTo: .mov))
        for input in [video, audio] {
            input.expectsMediaDataInRealTime = true
            guard writer.canAdd(input) else { throw CameraError("The video file could not be set up.") }
            writer.add(input)
        }
        guard writer.startWriting() else { throw writer.error ?? CameraError("The video file could not be started.") }
        return Recording(writer: writer, video: video, audio: audio)
    }

    /// Closes the file. Returns nil if nothing was recorded.
    func stopRecording() async -> FinishedRecording? {
        await withCheckedContinuation { continuation in
            captureQueue.async {
                guard let recording = self.recording else { return continuation.resume(returning: nil) }
                self.recording = nil
                let writer = recording.writer
                guard recording.hasStarted else {
                    writer.cancelWriting()
                    return continuation.resume(returning: nil)
                }
                func result() -> FinishedRecording {
                    FinishedRecording(url: writer.outputURL, droppedFrames: recording.droppedFrames, error: writer.error)
                }
                guard writer.status == .writing else { return continuation.resume(returning: result()) }
                recording.video.markAsFinished()
                recording.audio.markAsFinished()
                writer.finishWriting { continuation.resume(returning: result()) }
            }
        }
    }
}

extension CameraEngine: AVCaptureVideoDataOutputSampleBufferDelegate, AVCaptureAudioDataOutputSampleBufferDelegate {
    func captureOutput(_ output: AVCaptureOutput, didOutput buffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        let isVideo = output === videoOutput
        if !isVideo { onAudio?(buffer) }
        guard let recording, !recording.hasFailed else { return }

        if !recording.hasStarted {
            // The file starts at the first video frame, so it never opens on a black image.
            guard isVideo else { return }
            recording.writer.startSession(atSourceTime: CMSampleBufferGetPresentationTimeStamp(buffer))
            recording.hasStarted = true
        }
        let input = isVideo ? recording.video : recording.audio
        if recording.writer.status == .writing, input.isReadyForMoreMediaData {
            input.append(buffer)
        } else if isVideo {
            recording.droppedFrames += 1
        }
        if recording.writer.status == .failed {
            recording.hasFailed = true
            onInterruption?()
        }
    }

    func captureOutput(_ output: AVCaptureOutput, didDrop buffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        if let recording, recording.hasStarted { recording.droppedFrames += 1 }
    }
}
