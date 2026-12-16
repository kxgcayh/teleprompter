import Testing
import UIKit
@testable import Teleprompter

struct RecorderPolishTests {
    @MainActor
    @Test func dimmingTracksRevisionsAndSurvivesReflow() throws {
        let text = "🎤 Selamat pagi semuanya. Ini contoh naskah untuk dibaca."
        let words = ScriptWord.split(text)
        let prompt = PromptTextView(frame: CGRect(x: 0, y: 0, width: 180, height: 100))
        prompt.setScript(text, words: words)
        prompt.setFontSize(26)
        let view = try #require(prompt.subviews.compactMap { $0 as? UITextView }.first)
        func alpha(_ word: Int) throws -> CGFloat {
            let value = view.textStorage.attribute(.foregroundColor, at: words[word].range.location, effectiveRange: nil)
            return try #require(value as? UIColor).cgColor.alpha
        }

        let original = prompt.offset(ofWord: 5)
        prompt.dimSpokenWords(through: 2)
        #expect(try alpha(2) < 1)
        #expect(try alpha(3) == 1)
        #expect(prompt.offset(ofWord: 5) == original)
        prompt.setFontSize(32)
        #expect(try alpha(2) < 1)
        prompt.dimSpokenWords(through: 0)
        #expect(try alpha(0) < 1)
        #expect(try alpha(1) == 1)
        prompt.dimSpokenWords(through: -1)
        #expect(try alpha(0) == 1)
    }

    @Test func onlyNormalForegroundStopsOfferDeletion() throws {
        let url = URL.temporaryDirectory.appending(path: UUID().uuidString)
        let take = FinishedRecording(url: url, droppedFrames: 3, error: nil)
        let review = try #require(TakeReview(take: take, requested: true, active: true))
        #expect(review.url == url)
        #expect(review.droppedFrames == 3)
        #expect(TakeReview(take: take, requested: false, active: true) == nil)
        #expect(TakeReview(take: take, requested: true, active: false) == nil)
        let interrupted = FinishedRecording(url: url, droppedFrames: 0, error: CameraError("Interrupted"))
        #expect(TakeReview(take: interrupted, requested: true, active: true) == nil)
    }

    @Test func discardOnlyRemovesReviewedFile() throws {
        let directory = URL.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appending(path: "take.mov")
        let other = directory.appending(path: "another.mov")
        try Data([1]).write(to: url)
        try Data([2]).write(to: other)
        let take = FinishedRecording(url: url, droppedFrames: 0, error: nil)
        let review = try #require(TakeReview(take: take, requested: true, active: true))
        #expect(FileManager.default.fileExists(atPath: url.path))
        try review.delete()
        #expect(!FileManager.default.fileExists(atPath: url.path))
        #expect(try Data(contentsOf: other) == Data([2]))
        #expect(throws: (any Error).self) { try review.delete() }
    }

    @Test func lockDescriptionOnlyNamesSupportedControls() {
        let both: CameraLocks = [.exposure, .focus]
        #expect(both.label == "Exposure and focus")
        #expect(CameraLocks.exposure.label == "Exposure")
        #expect(CameraLocks.focus.label == "Focus")
        #expect(CameraLocks().isEmpty)
    }
}
