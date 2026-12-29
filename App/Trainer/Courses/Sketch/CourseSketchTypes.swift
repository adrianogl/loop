import FITReader
import Foundation
import Metrics

struct CourseMarksSketch: Codable, Sendable, Equatable {
    var marks: [CourseMark] = []
    var hasChangedCrossings = false
    var removedCrossings: [Coordinate] = []
}

struct CourseSketch: Codable, Sendable, Equatable, Identifiable {
    var id: String
    var name = ""
    var kind = CourseKind.loop
    var isFreehand = false
    var isMarking = false
    var binding: CourseWorkoutType?
    var taps: [CourseEditorTap] = []
    var marks = CourseMarksSketch()
    var meters: Double?
    var updatedAt: Date
    var deleted = false

    func hasSameWork(as other: CourseSketch) -> Bool {
        name == other.name && kind == other.kind && binding == other.binding
            && taps.map(\.point) == other.taps.map(\.point) && taps.map(\.isFreehand) == other.taps.map(\.isFreehand)
            && taps.last?.closesFreehand == other.taps.last?.closesFreehand
            && marks.marks.map(\.id) == other.marks.marks.map(\.id) && marks.removedCrossings == other.marks.removedCrossings
    }
}

@MainActor
protocol CourseSketching {
    func save(_ sketch: CourseSketch) -> Bool
    func remove(_ id: String) -> Bool
}
