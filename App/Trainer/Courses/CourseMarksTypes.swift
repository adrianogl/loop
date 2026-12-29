import CoreLocation
import FITReader
import GarminAPI
import Metrics

struct CoursePosition {
    let offset: Double
    let meters: Double
    let lat: Double
    let lon: Double
}

struct CourseMapCover {
    let coordinate: CLLocationCoordinate2D
    let points: CGFloat
}

struct CourseMarkPasses: Equatable {
    let mark: CourseMark
    let meters: [Double]
}

struct CourseMarkPositions: Equatable {
    var water: [Double] = []
    var crossings: [Double] = []
}

struct CourseCrossingSearch: Equatable, Sendable {
    let points: [Coordinate]
    let gap: CourseCrossingGap
}

enum CourseCrossingGap: Equatable, Sendable {
    case none
    case failed
    case tooLong
}

enum CourseCrossingState: Equatable {
    case idle
    case loading
    case done(CourseCrossingGap)
}

protocol CourseCrossingSearching: Sendable {
    func crossings(along path: [GarminCoursePoint], retrying: Bool) async -> CourseCrossingSearch
}
