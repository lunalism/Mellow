import AVFoundation
import Foundation

/// ADR-060 V1 Export encoding profile (Accepted 2026-12-21): 1080 × 1920 Portrait, fixed 30 fps on the 1/30 grid,
/// SDR BT.709 (primaries / transfer / matrix), H.264 High Profile in MP4 at a 12 Mbps average with a keyframe at
/// least every second, and AAC-LC 48 kHz stereo at a constant 192 kbps. There is no user-selectable quality.
enum ExportProfile {
    static let width = 1080
    static let height = 1920
    static var renderSize: CGSize { CGSize(width: width, height: height) }
    static let framesPerSecond: Int32 = 30
    static let frameDuration = CMTime(value: 1, timescale: 30)
    static let videoAverageBitRate = 12_000_000
    /// At most one second between keyframes (expressed both as a frame count and a duration).
    static let maxKeyFrameInterval = 30
    static let maxKeyFrameIntervalDuration = 1.0
    static let videoMediaTimeScale: CMTimeScale = 600
    static let audioSampleRate = 48_000
    static let audioChannelCount = 2
    static let audioBitRate = 192_000
    static let fileType: AVFileType = .mp4
    static let fileExtension = "mp4"
    /// Fast-start MP4: the `moov` atom is written before `mdat` (owner-approved 2026-12-21, ADR-060). The writer then
    /// needs about one output size of temporary space next to the output at the end of the render (`.sb-*` sidecar);
    /// the storage requirement's `× 2` covers it.
    static let optimizesForNetworkUse = true

    /// H.264 High, BT.709 ×3, 12 Mbps average, ≤ 1 s keyframe interval.
    static var videoOutputSettings: [String: Any] {
        [AVVideoCodecKey: AVVideoCodecType.h264,
         AVVideoWidthKey: width,
         AVVideoHeightKey: height,
         AVVideoColorPropertiesKey: [AVVideoColorPrimariesKey: AVVideoColorPrimaries_ITU_R_709_2,
                                     AVVideoTransferFunctionKey: AVVideoTransferFunction_ITU_R_709_2,
                                     AVVideoYCbCrMatrixKey: AVVideoYCbCrMatrix_ITU_R_709_2],
         AVVideoCompressionPropertiesKey: [AVVideoAverageBitRateKey: videoAverageBitRate,
                                           AVVideoProfileLevelKey: AVVideoProfileLevelH264HighAutoLevel,
                                           AVVideoH264EntropyModeKey: AVVideoH264EntropyModeCABAC,
                                           AVVideoMaxKeyFrameIntervalKey: maxKeyFrameInterval,
                                           AVVideoMaxKeyFrameIntervalDurationKey: maxKeyFrameIntervalDuration,
                                           AVVideoExpectedSourceFrameRateKey: Int(framesPerSecond),
                                           AVVideoAllowFrameReorderingKey: true]]
    }

    /// AAC-LC 48 kHz stereo; the Constant strategy is what actually holds 192 kbps (spike: the encoder default gave
    /// 117–145 kbps).
    static var audioOutputSettings: [String: Any] {
        [AVFormatIDKey: kAudioFormatMPEG4AAC,
         AVSampleRateKey: audioSampleRate,
         AVNumberOfChannelsKey: audioChannelCount,
         AVEncoderBitRateKey: audioBitRate,
         AVEncoderBitRateStrategyKey: AVAudioBitRateStrategy_Constant,
         AVChannelLayoutKey: stereoLayoutData]
    }

    /// Decoded composition frames: BGRA (the caption overlay is drawn with Core Graphics), IOSurface-backed.
    static var readerVideoSettings: [String: Any] {
        [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
         kCVPixelBufferIOSurfacePropertiesKey as String: [String: Any]()]
    }

    /// Mixed audio handed to the encoder: interleaved 32-bit float stereo at 48 kHz (a mono Clip lands on both
    /// channels at the same level).
    static var readerAudioSettings: [String: Any] {
        [AVFormatIDKey: kAudioFormatLinearPCM,
         AVSampleRateKey: audioSampleRate,
         AVNumberOfChannelsKey: audioChannelCount,
         AVLinearPCMBitDepthKey: 32,
         AVLinearPCMIsFloatKey: true,
         AVLinearPCMIsBigEndianKey: false,
         AVLinearPCMIsNonInterleaved: false,
         AVChannelLayoutKey: stereoLayoutData]
    }

    private static var stereoLayoutData: Data {
        var layout = AudioChannelLayout()
        layout.mChannelLayoutTag = kAudioChannelLayoutTag_Stereo
        return Data(bytes: &layout, count: MemoryLayout<AudioChannelLayout>.size)
    }
}

/// Export file names (owner-approved 2026-12-21, ADR-060): `Mellow_yyyyMMdd_HHmm.mp4` in the device's time zone,
/// Gregorian calendar and ASCII digits whatever the locale. A name already used by a retained export gets a
/// deterministic `_2`, `_3`, … suffix.
enum ExportFileNaming {
    static let prefix = "Mellow_"

    static func baseName(for date: Date, timeZone: TimeZone = .current) -> String {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = timeZone
        formatter.dateFormat = "yyyyMMdd_HHmm"
        return prefix + formatter.string(from: date)
    }

    /// The first free name among `base.mp4`, `base_2.mp4`, `base_3.mp4`, … (`taken` compared case-insensitively, as
    /// the file system and most share targets do).
    static func fileName(for date: Date, taken: Set<String>, timeZone: TimeZone = .current) -> String {
        let base = baseName(for: date, timeZone: timeZone)
        let lowered = Set(taken.map { $0.lowercased() })
        var index = 1
        while true {
            let name = (index == 1 ? base : "\(base)_\(index)") + "." + ExportProfile.fileExtension
            if !lowered.contains(name.lowercased()) { return name }
            index += 1
        }
    }
}
