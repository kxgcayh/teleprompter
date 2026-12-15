import AVFoundation
import SwiftUI

struct RecorderView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.openURL) private var openURL

    @AppStorage(Setting.resolution.key) private var resolution = Setting.resolution.value
    @AppStorage(Setting.frameRate.key) private var frameRate = Setting.frameRate.value
    @AppStorage(Setting.wordsPerMinute.key) private var wordsPerMinute = Setting.wordsPerMinute.value
    @AppStorage(Setting.fontSize.key) private var fontSize = Setting.fontSize.value
    @AppStorage(Setting.stripHeight.key) private var stripHeight = Setting.stripHeight.value
    @AppStorage(Setting.stripOpacity.key) private var stripOpacity = Setting.stripOpacity.value
    @AppStorage(Setting.mirrorText.key) private var mirrorText = Setting.mirrorText.value
    @AppStorage(Setting.countdown.key) private var countdown = Setting.countdown.value

    @State private var model: RecorderModel

    init(script: Script) {
        let scrollMode = AppStorage(wrappedValue: Setting.scrollMode.value, Setting.scrollMode.key).wrappedValue
        let speed = AppStorage(wrappedValue: Setting.wordsPerMinute.value, Setting.wordsPerMinute.key).wrappedValue
        let language = AppStorage(wrappedValue: Setting.language.value, Setting.language.key).wrappedValue
        let codec = AppStorage(wrappedValue: Setting.codec.value, Setting.codec.key).wrappedValue
        _model = State(initialValue: RecorderModel(text: script.text, scrollMode: scrollMode, wordsPerMinute: speed, language: language, codec: codec))
    }

    var body: some View {
        ZStack {
            CameraPreview(session: model.camera.session)
                .ignoresSafeArea()
            // Inside the safe area, so the strip starts right below the Dynamic Island.
            VStack(spacing: 8) {
                strip
                status
                Spacer()
                if case .unavailable(let reason) = model.phase {
                    unavailable(reason)
                    Spacer()
                }
                controls
            }
            if case .countdown(let second) = model.phase {
                Text("\(second)")
                    .font(.system(size: 140, weight: .bold, design: .rounded))
                    .shadow(radius: 8)
                    .allowsHitTesting(false)
            }
        }
        .background(.black)
        .foregroundStyle(.white)
        .environment(\.colorScheme, .dark)
        .statusBarHidden()
        .persistentSystemOverlays(.hidden)
        .task { await model.prepare(resolution: resolution, frameRate: frameRate) }
        .onAppear { UIApplication.shared.isIdleTimerDisabled = true }
        .onDisappear {
            UIApplication.shared.isIdleTimerDisabled = false
            model.close()
        }
        .onChange(of: scenePhase) {
            if scenePhase == .background { Task { await model.stopForInterruption() } }
        }
        .onChange(of: wordsPerMinute) { model.wordsPerMinute = wordsPerMinute }
        .alert("Recording", isPresented: Binding(get: { model.errorMessage != nil }, set: { if !$0 { model.errorMessage = nil } })) {
            Button("OK") {}
        } message: {
            Text(model.errorMessage ?? "")
        }
    }

    private var strip: some View {
        PromptText(view: model.prompt, fontSize: fontSize)
            .scaleEffect(x: mirrorText ? -1 : 1)
            .padding(.horizontal, 16)
            .padding(.vertical, 4)
            .frame(height: stripHeight)
            .background(.black.opacity(stripOpacity))
            .contentShape(Rectangle())
            .onTapGesture { model.togglePause() }
            .accessibilityElement()
            .accessibilityLabel("Script")
            .accessibilityHint("Pauses or resumes scrolling while recording")
            .accessibilityAddTraits(.isButton)
    }

    @ViewBuilder private var status: some View {
        HStack(spacing: 8) {
            if case .recording(let start) = model.phase {
                Circle().fill(.red).frame(width: 8, height: 8)
                Text(start, style: .timer).monospacedDigit()
                if model.isPaused {
                    Text("Scrolling paused")
                } else if let reason = model.fallbackReason {
                    Text("\(reason), fixed speed")
                }
            } else if model.phase == .saving {
                Text("Saving…")
            } else {
                Text(model.notice ?? model.formatDescription)
            }
        }
        .font(.footnote.weight(.medium))
        .lineLimit(1)
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(.black.opacity(0.5), in: .capsule)
    }

    private func unavailable(_ reason: String) -> some View {
        VStack(spacing: 12) {
            Text(reason).multilineTextAlignment(.center)
            Button("Open Settings") { openURL(URL(string: UIApplication.openSettingsURLString)!) }
                .buttonStyle(.bordered)
        }
        .padding()
    }

    private var controls: some View {
        VStack(spacing: 16) {
            Picker("Scroll mode", selection: $model.scrollMode) {
                ForEach(ScrollMode.allCases) { Text($0.label).tag($0) }
            }
            .pickerStyle(.segmented)
            HStack {
                adjuster("Speed", text: "\(Int(wordsPerMinute)) wpm", value: $wordsPerMinute, step: 10, range: Setting.speedRange)
                Spacer()
                adjuster("Text size", text: "\(Int(fontSize)) pt", value: $fontSize, step: 2, range: Setting.fontRange)
            }
            ZStack {
                recordButton
                HStack {
                    Button { dismiss() } label: {
                        Image(systemName: "xmark").font(.title3.weight(.semibold)).frame(width: 48, height: 48)
                    }
                    .accessibilityLabel("Close")
                    .disabled(model.isBusy)
                    .opacity(model.isBusy ? 0.3 : 1)
                    Spacer()
                }
            }
        }
        .padding(16)
        .background(.black.opacity(0.5))
    }

    private func adjuster(_ name: String, text: String, value: Binding<Double>, step: Double, range: ClosedRange<Double>) -> some View {
        HStack(spacing: 0) {
            Button { value.wrappedValue = max(value.wrappedValue - step, range.lowerBound) } label: {
                Image(systemName: "minus").frame(width: 44, height: 44).contentShape(Rectangle())
            }
            .accessibilityLabel("Decrease \(name)")
            Text(text).font(.footnote).monospacedDigit().frame(width: 60)
            Button { value.wrappedValue = min(value.wrappedValue + step, range.upperBound) } label: {
                Image(systemName: "plus").frame(width: 44, height: 44).contentShape(Rectangle())
            }
            .accessibilityLabel("Increase \(name)")
        }
        .background(.white.opacity(0.15), in: .capsule)
    }

    private var recordButton: some View {
        let showsStop = model.phase != .ready
        let isEnabled: Bool = switch model.phase {
        case .ready, .countdown, .recording: true
        case .preparing, .unavailable, .saving: false
        }
        return Button { model.recordButtonTapped(countdown: countdown) } label: {
            ZStack {
                Circle().stroke(.white, lineWidth: 4).frame(width: 72, height: 72)
                RoundedRectangle(cornerRadius: showsStop && isEnabled ? 6 : 29)
                    .fill(.red)
                    .frame(width: showsStop && isEnabled ? 30 : 58, height: showsStop && isEnabled ? 30 : 58)
            }
            .contentShape(Circle())
        }
        .accessibilityLabel(showsStop && isEnabled ? "Stop" : "Record")
        .disabled(!isEnabled)
        .opacity(isEnabled ? 1 : 0.4)
    }
}

private struct CameraPreview: UIViewRepresentable {
    let session: AVCaptureSession

    final class PreviewView: UIView {
        override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
        var previewLayer: AVCaptureVideoPreviewLayer { layer as! AVCaptureVideoPreviewLayer }
    }

    func makeUIView(context: Context) -> PreviewView {
        let view = PreviewView()
        view.previewLayer.videoGravity = .resizeAspectFill
        view.previewLayer.session = session
        return view
    }

    func updateUIView(_ view: PreviewView, context: Context) {}
}
