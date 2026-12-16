import SwiftUI
import Testing
@testable import Teleprompter

@MainActor
struct PromptStripTests {
    @Test func previewUsesRecorderInsets() throws {
        let prompt = PromptTextView(frame: .zero)
        prompt.setScript("Take a breath and begin.", words: [])
        let host = UIHostingController(rootView: PromptStrip(prompt: prompt).frame(width: 393))
        let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        window.rootViewController = host
        window.isHidden = false
        defer { window.isHidden = true }
        window.layoutIfNeeded()
        host.view.layoutIfNeeded()

        let width = AppStorage(wrappedValue: Setting.textWidth.value, Setting.textWidth.key).wrappedValue
        let height = AppStorage(wrappedValue: Setting.stripHeight.value, Setting.stripHeight.key).wrappedValue
        #expect(abs(prompt.bounds.width - (393 - 32) * width) < 1)
        #expect(abs(prompt.bounds.height - (height - 8)) < 1)
    }
}
