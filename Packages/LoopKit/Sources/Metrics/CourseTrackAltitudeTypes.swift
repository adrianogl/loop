public struct CourseTrackMatch: Equatable, Sendable {
    public let coverage: Double
    public let altitudes: [Double?]
}

struct TrackPoint {
    let plane: PlanePoint
    let altitude: Double
    let position: Double
}

struct TrackCell: Hashable {
    let column: Int
    let row: Int
}

struct TrackPassage {
    let offset: Double
    let position: Double
    let altitude: Double
}

struct TrackStop {
    let index: Int
    let meters: Double
    let passages: [TrackPassage]
}

struct TrackChain {
    let jumps: Int
    let offset: Double
    let previous: Int

    func isBetter(than other: TrackChain) -> Bool {
        (jumps, offset) < (other.jumps, other.offset)
    }
}
