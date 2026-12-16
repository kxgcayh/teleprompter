import Speech
import SwiftUI

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss

    @AppStorage(Setting.resolution.key) private var resolution = Setting.resolution.value
    @AppStorage(Setting.frameRate.key) private var frameRate = Setting.frameRate.value
    @AppStorage(Setting.codec.key) private var codec = Setting.codec.value
    @AppStorage(Setting.scrollMode.key) private var scrollMode = Setting.scrollMode.value
    @AppStorage(Setting.wordsPerMinute.key) private var wordsPerMinute = Setting.wordsPerMinute.value
    @AppStorage(Setting.fontSize.key) private var fontSize = Setting.fontSize.value
    @AppStorage(Setting.textWidth.key) private var textWidth = Setting.textWidth.value
    @AppStorage(Setting.stripHeight.key) private var stripHeight = Setting.stripHeight.value
    @AppStorage(Setting.stripOpacity.key) private var stripOpacity = Setting.stripOpacity.value
    @AppStorage(Setting.mirrorText.key) private var mirrorText = Setting.mirrorText.value
    @AppStorage(Setting.language.key) private var language = Setting.language.value
    @AppStorage(Setting.countdown.key) private var countdown = Setting.countdown.value

    private enum ModelState { case checking, missing, downloading, installed, failed }
    @State private var modelState = ModelState.checking
    @State private var languages: [String] = []

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Resolution", selection: $resolution) {
                        ForEach(VideoResolution.allCases) { Text($0.label).tag($0) }
                    }
                    Picker("Frame rate", selection: $frameRate) {
                        ForEach(VideoFrameRate.allCases) { Text($0.label).tag($0) }
                    }
                    Picker("Codec", selection: $codec) {
                        ForEach(VideoCodec.allCases) { Text($0.label).tag($0) }
                    }
                    Toggle("3-second countdown", isOn: $countdown)
                } header: {
                    Text("Recording")
                } footer: {
                    Text("If the camera doesn't support a choice, the closest one is used. The recorder shows the actual format.")
                }
                Section("Scrolling") {
                    Picker("Default mode", selection: $scrollMode) {
                        ForEach(ScrollMode.allCases) { Text($0.label).tag($0) }
                    }
                    slider("Speed", text: "\(Int(wordsPerMinute)) wpm", value: $wordsPerMinute, in: Setting.speedRange, step: 10)
                }
                Section {
                    Picker("Language", selection: $language) {
                        ForEach(languages.contains(language) ? languages : [language] + languages, id: \.self) {
                            Text(Self.name(of: $0)).tag($0)
                        }
                    }
                    .pickerStyle(.navigationLink)
                    if language == IndonesianDictation.language {
                        modelStatus
                    }
                } header: {
                    Text("Voice")
                } footer: {
                    if language == IndonesianDictation.language && modelState != .installed {
                        Text("Download the Indonesian language files once to follow your voice offline. Until then, the script scrolls at fixed speed.")
                    } else {
                        Text("Voice recognition runs on this iPhone. For other languages, use fixed speed.")
                    }
                }
                Section {
                    NavigationLink("Text strip") { stripSettings }
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
            .task { languages = await Self.onDeviceLanguages() }
        }
    }

    @ViewBuilder private var modelStatus: some View {
        switch modelState {
        case .checking:
            ProgressView("Checking Indonesian…")
                .task {
                    let status = await AssetInventory.status(forModules: [IndonesianDictation.module()])
                    modelState = status == .installed ? .installed : .missing
                }
        case .missing, .failed:
            Button(modelState == .failed ? "Retry Indonesian download" : "Download Indonesian") {
                modelState = .downloading
            }
        case .downloading:
            ProgressView("Downloading Indonesian…")
                .task {
                    do {
                        try await IndonesianDictation.install()
                        modelState = .installed
                    } catch {
                        modelState = .failed
                    }
                }
        case .installed:
            Label("Indonesian ready offline", systemImage: "checkmark.circle")
        }
    }

    private var stripSettings: some View {
        VStack(spacing: 0) {
            Form {
                Section {
                    slider("Text size", text: "\(Int(fontSize)) pt", value: $fontSize, in: Setting.fontRange, step: 2)
                    slider("Text width", text: textWidth.formatted(.percent.precision(.fractionLength(0))), value: $textWidth, in: Setting.textWidthRange, step: 0.05)
                    slider("Height", text: "\(Int(stripHeight)) pt", value: $stripHeight, in: Setting.stripHeightRange, step: 10)
                    slider("Opacity", text: stripOpacity.formatted(.percent.precision(.fractionLength(0))), value: $stripOpacity, in: 0...1, step: 0.05)
                    Toggle("Mirror text", isOn: $mirrorText)
                }
            }
            StripPreview()
        }
        .navigationTitle("Text strip")
    }

    private func slider(_ name: String, text: String, value: Binding<Double>, in range: ClosedRange<Double>, step: Double) -> some View {
        VStack {
            LabeledContent(name, value: text)
            Slider(value: value, in: range, step: step) { Text(name) }
        }
    }

    private static func name(of identifier: String) -> String {
        Locale.current.localizedString(forIdentifier: identifier) ?? identifier
    }

    /// Off the main thread, because it creates a recognizer for every language.
    private nonisolated static func onDeviceLanguages() async -> [String] {
        await Task.detached {
            let supported = await DictationTranscriber.supportedLocale(equivalentTo: Locale(identifier: IndonesianDictation.language)) != nil
            let legacy = SFSpeechRecognizer.supportedLocales()
                .filter { SFSpeechRecognizer(locale: $0)?.supportsOnDeviceRecognition == true }
                .map { $0.identifier(.bcp47) }
            return IndonesianDictation.languages(legacy: legacy, supported: supported)
                .sorted { (Locale.current.localizedString(forIdentifier: $0) ?? $0) < (Locale.current.localizedString(forIdentifier: $1) ?? $1) }
        }.value
    }
}

private struct StripPreview: View {
    @State private var sample: PromptTextView = {
        let view = PromptTextView(frame: .zero)
        view.setScript("""
        Look into the lens and take a breath. When you're ready, start speaking at your own pace.
        Leave a little space between ideas. A short pause gives your audience time to listen.
        Keep your eyes near the top of the screen and let the words come to you.
        """, words: [])
        return view
    }()

    var body: some View {
        PromptStrip(prompt: sample)
            .background(LinearGradient(colors: [.indigo, .teal], startPoint: .topLeading, endPoint: .bottomTrailing))
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}
