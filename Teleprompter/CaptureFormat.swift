import AVFoundation

/// The parts of a camera format that matter when choosing one.
struct CaptureFormat: Equatable {
    var width: Int
    var height: Int
    var minRate: Double
    var maxRate: Double
    /// 8-bit video range: works with both HEVC and H.264.
    var isStandard: Bool

    /// Picks the resolution first, then the frame rate closest to the target. Only 16:9 is used.
    static func choose(from formats: [CaptureFormat], resolution: VideoResolution, frameRate: VideoFrameRate) -> (index: Int, rate: Double)? {
        let wide = formats.indices.filter { formats[$0].width * 9 == formats[$0].height * 16 }
        let heights = wide.map { formats[$0].height }
        guard let height = heights.filter({ $0 <= resolution.maxHeight }).max() ?? heights.min() else { return nil }

        func rate(_ format: CaptureFormat) -> Double { min(max(frameRate.target, format.minRate), format.maxRate) }
        let best = wide.filter { formats[$0].height == height }.min { a, b in
            let (a, b) = (formats[a], formats[b])
            let (missA, missB) = (abs(rate(a) - frameRate.target), abs(rate(b) - frameRate.target))
            // Compare rates directly: near greatestFiniteMagnitude the differences round to equal.
            if rate(a) != rate(b) { return missA == missB ? rate(a) > rate(b) : missA < missB }
            if a.isStandard != b.isStandard { return a.isStandard }
            // High-speed formats trade image quality for speed.
            return a.maxRate < b.maxRate
        }
        return best.map { ($0, rate(formats[$0])) }
    }
}

extension CaptureFormat {
    init(_ format: AVCaptureDevice.Format) {
        let size = CMVideoFormatDescriptionGetDimensions(format.formatDescription)
        let ranges = format.videoSupportedFrameRateRanges
        self.init(
            width: Int(size.width),
            height: Int(size.height),
            minRate: ranges.map(\.minFrameRate).min() ?? 30,
            maxRate: ranges.map(\.maxFrameRate).max() ?? 30,
            isStandard: CMFormatDescriptionGetMediaSubType(format.formatDescription) == kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange
        )
    }
}
