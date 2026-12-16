import SwiftUI
import Testing
@testable import Teleprompter

@MainActor
struct PromptStripTests {
    @Test(arguments: [false, true])
    func stripInsetsAtLargestFont(preview: Bool) throws {
        let height = Setting.stripHeightRange.lowerBound
        let suite = UUID().uuidString
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set(height, forKey: Setting.stripHeight.key)
        defaults.set(Setting.fontRange.upperBound, forKey: Setting.fontSize.key)
        let prompt = PromptTextView(frame: .zero)
        prompt.setScript("Take a breath and begin.", words: [])
        let strip = preview ? PromptStrip(prompt: prompt, topInset: 8) : PromptStrip(prompt: prompt)
        let host = UIHostingController(rootView: strip
            .defaultAppStorage(defaults)
            .frame(width: 393, height: height))
        let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        window.rootViewController = host
        window.isHidden = false
        defer { window.isHidden = true }
        window.layoutIfNeeded()
        host.view.layoutIfNeeded()

        let stripTop = host.view.safeAreaLayoutGuide.layoutFrame.midY - height / 2
        let textTop = prompt.convert(CGPoint.zero, to: host.view).y
        let topInset: CGFloat = preview ? 8 : 4
        #expect(abs(textTop - stripTop - topInset) < 1)
        #expect(abs(prompt.bounds.width - (393 - 32) * Setting.textWidth.value) < 1)
        #expect(abs(prompt.bounds.height - (height - topInset - 4)) < 1)
        #expect(prompt.lineHeight > 48)
        #expect(prompt.lineHeight <= prompt.bounds.height)
    }
}
