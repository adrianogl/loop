import FITReader
import GarminAPI

struct CourseMarksDraft: Equatable {
    private typealias C = CourseMarksConstants

    private(set) var marks: [CourseMark] = []
    private(set) var hasChangedCrossings = false
    private var suggestedIds: Set<String> = []
    private var removedCrossings: [Coordinate] = []

    init(_ sketch: CourseMarksSketch = CourseMarksSketch()) {
        marks = sketch.marks
        hasChangedCrossings = sketch.hasChangedCrossings
        removedCrossings = sketch.removedCrossings
    }

    var sketch: CourseMarksSketch {
        CourseMarksSketch(
            marks: marks.filter { !suggestedIds.contains($0.id) }, hasChangedCrossings: hasChangedCrossings, removedCrossings: removedCrossings
        )
    }

    mutating func toggle(_ kind: CourseMarkKind, near coordinate: Coordinate, on path: [GarminCoursePoint], reach: Double) {
        if let mark = nearest(kind, to: coordinate, reach: max(reach, C.tapReachMeters)) {
            remove(mark)
        } else if let mark = CourseMarks.placed(kind, near: coordinate, on: path, reach: max(reach, C.pathReachMeters)) {
            if kind == .crossing { hasChangedCrossings = true }
            insert([mark])
        }
    }

    mutating func suggest(_ suggested: [CourseMark]) {
        dropSuggested()
        let taken = removedCrossings + marks.filter { $0.kind == .crossing }.map(CourseMarks.coordinate)
        let kept = suggested.filter { mark in
            !taken.contains { CourseEditorGeometry.meters($0, CourseMarks.coordinate(mark)) < C.crossingSpacingMeters }
        }
        suggestedIds = Set(kept.map(\.id))
        insert(kept)
    }

    mutating func move(to path: [GarminCoursePoint]) {
        dropSuggested()
        marks = CourseMarks.moved(marks, to: path)
        insert([])
    }

    private mutating func remove(_ mark: CourseMark) {
        marks.removeAll { $0.id == mark.id }
        guard mark.kind == .crossing else { return }
        hasChangedCrossings = true
        if suggestedIds.remove(mark.id) != nil { removedCrossings.append(CourseMarks.coordinate(mark)) }
    }

    private mutating func dropSuggested() {
        marks.removeAll { suggestedIds.contains($0.id) }
        suggestedIds = []
    }

    private mutating func insert(_ added: [CourseMark]) {
        marks = (marks + added).sorted { $0.meters < $1.meters }
    }

    private func nearest(_ kind: CourseMarkKind, to coordinate: Coordinate, reach: Double) -> CourseMark? {
        marks
            .filter { $0.kind == kind }
            .map { (mark: $0, meters: CourseEditorGeometry.meters(CourseMarks.coordinate($0), coordinate)) }
            .filter { $0.meters <= reach }
            .min { $0.meters < $1.meters }?.mark
    }
}
