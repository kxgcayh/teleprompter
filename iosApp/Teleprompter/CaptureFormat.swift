import TeleprompterCore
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
        let candidates = formats.map {
            VideoFormat(width: Int64($0.width), height: Int64($0.height),
                        minRate: $0.minRate, maxRate: $0.maxRate, standard: $0.isStandard)
        }
        let choice = FormatSelection.shared.choose(formats: candidates, maxHeight: Int64(resolution.maxHeight),
                                                   target: frameRate.target)
        return choice.map { (Int($0.index), $0.rate) }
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
