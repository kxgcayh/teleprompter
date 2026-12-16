import SwiftUI
import UIKit

/// Shows the script and knows on which line each word sits. Also provides the per-frame tick for scrolling.
final class PromptTextView: UIView {
    var onTick: ((Double) -> Void)?

    // TextKit 1, because it gives the exact position of every line up front.
    private let textView = UITextView(usingTextLayoutManager: false)
    private var text = ""
    private var words: [ScriptWord] = []
    private(set) var spokenLength = 0
    private var fontSize = 0.0
    private var lineTops: [CGFloat] = []
    private var laidOutSize = CGSize.zero
    private var link: CADisplayLink?

    private(set) var lineHeight: CGFloat = 1

    override init(frame: CGRect) {
        super.init(frame: frame)
        textView.backgroundColor = .clear
        textView.isUserInteractionEnabled = false
        textView.showsVerticalScrollIndicator = false
        textView.contentInsetAdjustmentBehavior = .never
        textView.textContainer.lineFragmentPadding = 0
        addSubview(textView)
        clipsToBounds = true
    }

    required init?(coder: NSCoder) { fatalError("Not used from a storyboard") }

    func setScript(_ text: String, words: [ScriptWord]) {
        spokenLength = 0
        self.text = text
        self.words = words
        layOutText()
    }

    /// TextKit and ScriptWord both use UTF-16 offsets. Recolor only the words that changed.
    func dimSpokenWords(through index: Int) {
        let end = words.indices.contains(index) ? NSMaxRange(words[index].range) : 0
        guard end != spokenLength else { return }
        let change = NSRange(location: min(end, spokenLength), length: abs(end - spokenLength))
        let color = end > spokenLength ? UIColor.white.withAlphaComponent(0.48) : .white
        spokenLength = end
        guard NSMaxRange(change) <= textView.textStorage.length else { return }
        textView.textStorage.addAttribute(.foregroundColor, value: color, range: change)
    }

    func setFontSize(_ size: Double) {
        guard size != fontSize else { return }
        fontSize = size
        layOutText()
    }

    // MARK: Positions

    var offset: CGFloat {
        get { currentOffset }
        set {
            currentOffset = min(max(newValue, 0), lineTops.last ?? 0)
            textView.contentOffset = CGPoint(x: 0, y: currentOffset)
        }
    }
    // Kept apart from contentOffset, which rounds to whole pixels and would stall slow scrolling.
    private var currentOffset: CGFloat = 0

    /// The offset that puts this word's line at the top.
    func offset(ofWord index: Int) -> CGFloat {
        guard !lineTops.isEmpty else { return 0 }
        return lineTops[min(max(index, 0), lineTops.count - 1)]
    }

    var topWord: Int {
        lineTops.firstIndex { $0 >= currentOffset - lineHeight / 2 } ?? max(lineTops.count - 1, 0)
    }

    var pointsPerWord: CGFloat {
        lineTops.isEmpty ? 0 : (lineTops[lineTops.count - 1] + lineHeight) / CGFloat(lineTops.count)
    }

    // MARK: Layout

    override func layoutSubviews() {
        super.layoutSubviews()
        guard bounds.size != laidOutSize else { return }
        let isSameWidth = bounds.width == laidOutSize.width
        laidOutSize = bounds.size
        if isSameWidth {
            // The lines stay where they are, so resizing the strip doesn't move the text.
            fitHeight()
            offset = currentOffset
        } else {
            layOutText()
        }
    }

    private func fitHeight() {
        textView.frame = bounds
        // Room below the text so the last line can reach the top.
        textView.textContainerInset = UIEdgeInsets(top: 0, left: 0, bottom: max(bounds.height, 0), right: 0)
    }

    private func layOutText() {
        guard fontSize > 0, bounds.width > 0 else { return }
        let keptWord = topWord
        let font = UIFont.systemFont(ofSize: fontSize, weight: .semibold)
        let paragraph = NSMutableParagraphStyle()
        paragraph.lineSpacing = 4
        lineHeight = font.lineHeight + paragraph.lineSpacing

        fitHeight()
        textView.attributedText = NSAttributedString(string: text, attributes: [
            .font: font, .paragraphStyle: paragraph, .foregroundColor: UIColor.white,
        ])
        if spokenLength > 0 {
            textView.textStorage.addAttribute(.foregroundColor, value: UIColor.white.withAlphaComponent(0.48),
                                              range: NSRange(location: 0, length: spokenLength))
        }
        let layout = textView.layoutManager
        layout.ensureLayout(for: textView.textContainer)
        lineTops = words.map { word in
            let glyph = layout.glyphIndexForCharacter(at: word.range.location)
            return layout.lineFragmentRect(forGlyphAt: glyph, effectiveRange: nil).minY
        }
        offset = offset(ofWord: keptWord)
    }

    // MARK: Ticks

    override func didMoveToWindow() {
        super.didMoveToWindow()
        link?.invalidate()
        link = nil
        if window != nil, onTick != nil {
            link = CADisplayLink(target: self, selector: #selector(tick))
            link?.add(to: .main, forMode: .common)
        }
    }

    @objc private func tick(_ link: CADisplayLink) {
        // Capped so a hiccup doesn't make the text jump.
        onTick?(min(link.targetTimestamp - link.timestamp, 0.1))
    }
}

struct PromptText: UIViewRepresentable {
    let view: PromptTextView
    let fontSize: Double

    func makeUIView(context: Context) -> PromptTextView { view }
    func updateUIView(_ view: PromptTextView, context: Context) { view.setFontSize(fontSize) }
}

struct PromptStrip: View {
    let prompt: PromptTextView
    var topInset: CGFloat = 4

    @AppStorage(Setting.fontSize.key) private var fontSize = Setting.fontSize.value
    @AppStorage(Setting.textWidth.key) private var textWidth = Setting.textWidth.value
    @AppStorage(Setting.stripHeight.key) private var stripHeight = Setting.stripHeight.value
    @AppStorage(Setting.stripOpacity.key) private var stripOpacity = Setting.stripOpacity.value
    @AppStorage(Setting.mirrorText.key) private var mirrorText = Setting.mirrorText.value

    var body: some View {
        GeometryReader { geometry in
            PromptText(view: prompt, fontSize: fontSize)
                .frame(width: max(geometry.size.width - 32, 0) * textWidth)
                .scaleEffect(x: mirrorText ? -1 : 1)
                .mask {
                    // Keep the active line readable at the top, even on a short strip.
                    let height = max(geometry.size.height, 1)
                    LinearGradient(stops: [
                        .init(color: .clear, location: 0),
                        .init(color: .black, location: 5 / height),
                        .init(color: .black, location: 1 - min(24 / height, 0.2)),
                        .init(color: .clear, location: 1)
                    ], startPoint: .top, endPoint: .bottom)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .padding(.top, topInset)
        .padding(.bottom, 4)
        .frame(height: stripHeight)
        .background(.black.opacity(stripOpacity))
    }
}
