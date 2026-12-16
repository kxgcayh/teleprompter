import TeleprompterCore
import Foundation

struct ScriptWord: Equatable {
    /// Lowercased, without accents or punctuation, so it can be compared with recognized speech.
    let text: String
    let range: NSRange

    static func split(_ string: String) -> [ScriptWord] {
        let source = string as NSString
        var words: [ScriptWord] = []
        source.enumerateSubstrings(in: NSRange(location: 0, length: source.length), options: .byWords) { word, range, _, _ in
            guard let word else { return }
            let folded = word.folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: nil)
            let text = String(String.UnicodeScalarView(folded.unicodeScalars.filter(CharacterSet.alphanumerics.contains)))
            if !text.isEmpty { words.append(ScriptWord(text: text, range: range)) }
        }
        return words
    }
}

/// Tracks how far into the script the speaker is, from the latest recognized words.
final class ScriptMatcher {
    let words: [ScriptWord]
    private let matcher: WordMatcher
    var position: Int { Int(matcher.position) }

    init(script: String) {
        words = ScriptWord.split(script)
        matcher = WordMatcher(words: words.map(\.text))
    }

    func move(to position: Int) {
        matcher.move(index: Int32(clamping: position))
    }

    func advance(heard text: String) -> Bool {
        // A truncated first word is unreliable. Keep native segmentation and TextKit ranges together.
        let tail = ScriptWord.split(String(text.suffix(200)))
        let heard = text.count > 200 ? tail.dropFirst() : tail[...]
        return matcher.advance(heard: heard.map(\.text))
    }
}
