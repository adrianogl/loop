import CoreGraphics
import GarminAPI
import Insights
import Metrics

enum CourseMapLeg: Hashable, Sendable, CaseIterable {
    case whole
    case out
    case back
}

enum CourseMapPlace: Equatable {
    case stretch(ClosedRange<Double>)
    case hill(ClosedRange<Double>?)
    case outside

    var range: ClosedRange<Double>? {
        switch self {
        case .stretch(let range): range
        case .hill(let range): range
        case .outside: nil
        }
    }
}

struct CourseMapStage: Equatable, Identifiable {
    let id: Int
    let kind: TrainerStepKind
    let terrain: CourseSegmentKind?
    let title: String
    let detail: String
    let pace: String?
    let place: CourseMapPlace
}

struct CourseMapScene {
    let range: ClosedRange<Double>
    let points: [GarminCoursePoint]
    let segments: [CourseSegment]
    let rest: [GarminCoursePoint]
    let hill: [GarminCoursePoint]
    let kilometerPath: [GarminCoursePoint]
    let terrain: [CourseSegment]
    let profile: [CourseProfilePoint]
    let turns: [Double]
    let marks: [CourseMark]
    let positions: CourseMarkPositions
    let stages: [CourseMapStage]
}

struct CourseMapReading: Equatable {
    let meters: Double
    let segment: CourseSegment?
    let altitude: Double
}

struct CourseMapFraming: Equatable {
    let leg: CourseMapLeg
    let stage: Int?
}

struct CourseKilometerMark: Equatable, Identifiable {
    let kilometer: Int
    let point: GarminCoursePoint
    let offset: CGSize

    var id: Int { kilometer }
}
