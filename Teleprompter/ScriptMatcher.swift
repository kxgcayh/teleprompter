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
struct ScriptMatcher {
    let words: [ScriptWord]
    /// Index of the last spoken script word, or -1 before anything is spoken.
    private(set) var position = -1

    init(script: String) {
        words = ScriptWord.split(script)
    }

    mutating func move(to position: Int) {
        self.position = min(max(position, -1), words.count - 1)
    }

    /// Returns true if the recognized text could be placed in the script.
    mutating func advance(heard text: String) -> Bool {
        // Only the tail matters. Cutting may split a word, so the first one is dropped.
        var heard = ScriptWord.split(String(text.suffix(200))).map(\.text)
        if text.count > 200 { heard = Array(heard.dropFirst()) }
        guard !heard.isEmpty, !words.isEmpty else { return false }

        // The short tail finds the place again quickly after a skipped or restarted sentence.
        for size in Set([min(heard.count, 8), min(heard.count, 5)]).sorted(by: >) {
            guard let match = bestMatch(for: Array(heard.suffix(size))) else { continue }
            // Partial results get revised; small steps back are noise, not a re-read.
            if match > position || match < position - 3 { position = match }
            return true
        }
        return false
    }

    /// Approximate substring search (edit distance with a free start) around the current position.
    private func bestMatch(for tail: [String]) -> Int? {
        let low = max(0, position - 60)
        let high = min(words.count, position + 81)
        guard low < high else { return nil }

        var previous = [Double](repeating: 0, count: high - low + 1)
        for (row, spoken) in tail.enumerated() {
            var current = [Double(row + 1)]
            for column in 1..<previous.count {
                let substitution = previous[column - 1] + Self.difference(spoken, words[low + column - 1].text)
                current.append(min(substitution, previous[column] + 1, current[column - 1] + 1))
            }
            previous = current
        }

        var best: (index: Int, cost: Double)?
        for column in 1..<previous.count {
            let index = low + column - 1
            let distance = index - position
            let error = previous[column] / Double(tail.count)
            let accepted = if tail.count <= 2 {
                error < 0.2 && (0...4).contains(distance)
            } else if (-3...15).contains(distance) {
                error <= 0.45
            } else {
                // A far jump needs several words in a row that match almost exactly.
                tail.count >= 5 && error <= 0.15
            }
            let cost = error + 0.005 * Double(abs(distance))
            if accepted, cost < best?.cost ?? .infinity { best = (index, cost) }
        }
        return best?.index
    }

    private static func difference(_ a: String, _ b: String) -> Double {
        if a == b { return 0 }
        // Covers half-recognized words and endings such as "record" / "recording".
        if min(a.count, b.count) >= 3, a.hasPrefix(b) || b.hasPrefix(a) { return 0.3 }
        return 1
    }
}
