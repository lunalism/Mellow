import CoreMedia

struct MediaTime: Codable, Hashable, Comparable, Sendable {
    let value: Int64
    let timescale: Int32

    init(value: Int64, timescale: Int32) throws {
        guard timescale > 0 else {
            throw DomainValidationError.invalidTimeScale
        }

        self.value = value
        self.timescale = timescale
    }

    static let zero = try! MediaTime(value: 0, timescale: 600)

    static func seconds(_ value: Int64) -> MediaTime {
        try! MediaTime(value: value, timescale: 1)
    }

    static func < (lhs: MediaTime, rhs: MediaTime) -> Bool {
        CMTimeCompare(lhs.cmTime, rhs.cmTime) < 0
    }

    static func + (lhs: MediaTime, rhs: MediaTime) -> MediaTime {
        let sum = CMTimeAdd(lhs.cmTime, rhs.cmTime)
        return try! MediaTime(value: sum.value, timescale: sum.timescale)
    }

    static func - (lhs: MediaTime, rhs: MediaTime) -> MediaTime {
        let difference = CMTimeSubtract(lhs.cmTime, rhs.cmTime)
        return try! MediaTime(value: difference.value, timescale: difference.timescale)
    }

    /// `self × count`, exact (frame k of a grid is `frameDuration.multiplied(by: k)`).
    func multiplied(by count: Int64) -> MediaTime {
        try! MediaTime(value: value * count, timescale: timescale)
    }

    /// Same instant whatever the representation (`15/30` and `300/600` are equal here, unlike `==`).
    func isSameTime(as other: MediaTime) -> Bool {
        CMTimeCompare(cmTime, other.cmTime) == 0
    }

    /// Seconds for display and gesture mapping only; edit values stay exact.
    var seconds: Double { Double(value) / Double(timescale) }

    private var cmTime: CMTime {
        CMTime(value: value, timescale: timescale)
    }
}
