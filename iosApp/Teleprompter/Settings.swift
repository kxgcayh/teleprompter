import Foundation

enum ScrollMode: String, CaseIterable, Identifiable {
    case voice, fixed
    var id: Self { self }
    var label: String { self == .voice ? "Follow voice" : "Fixed speed" }
}

enum VideoResolution: String, CaseIterable, Identifiable {
    case highest, uhd, hd1080, hd720
    var id: Self { self }
    var label: String {
        switch self {
        case .highest: "Highest"
        case .uhd: "4K"
        case .hd1080: "1080p"
        case .hd720: "720p"
        }
    }
    var maxHeight: Int {
        switch self {
        case .highest: .max
        case .uhd: 2160
        case .hd1080: 1080
        case .hd720: 720
        }
    }
}

enum VideoFrameRate: Int, CaseIterable, Identifiable {
    case highest = 0, fps60 = 60, fps30 = 30, fps24 = 24
    var id: Self { self }
    var label: String { self == .highest ? "Highest" : "\(rawValue) fps" }
    var target: Double { self == .highest ? .greatestFiniteMagnitude : Double(rawValue) }
}

enum VideoCodec: String, CaseIterable, Identifiable {
    case hevc, h264
    var id: Self { self }
    var label: String { self == .hevc ? "HEVC" : "H.264" }
}

/// AppStorage keys with their default values, so every screen agrees on both.
enum Setting {
    static let resolution = (key: "resolution", value: VideoResolution.highest)
    static let frameRate = (key: "frameRate", value: VideoFrameRate.highest)
    static let codec = (key: "codec", value: VideoCodec.hevc)
    static let scrollMode = (key: "scrollMode", value: ScrollMode.voice)
    static let wordsPerMinute = (key: "wordsPerMinute", value: 140.0)
    static let fontSize = (key: "fontSize", value: 26.0)
    /// Share of the available width.
    static let textWidth = (key: "textWidth", value: 1.0)
    static let stripHeight = (key: "stripHeight", value: 150.0)
    static let stripOpacity = (key: "stripOpacity", value: 0.55)
    static let mirrorText = (key: "mirrorText", value: false)
    static let language = (key: "language", value: "en-US")
    static let countdown = (key: "countdown", value: true)

    static let speedRange = 60.0...260.0
    static let fontRange = 16.0...48.0
    static let textWidthRange = 0.4...1.0
    static let stripHeightRange = 80.0...320.0
}
