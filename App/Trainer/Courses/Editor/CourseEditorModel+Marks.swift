import FITReader
import Metrics

extension CourseEditorModel {
    var marks: [CourseMark] { marking.draft.marks }
    var crossingState: CourseCrossingState { marking.search }
    var hasChangedCrossings: Bool { marking.draft.hasChangedCrossings }

    var drawnPositions: CourseMarkPositions { CourseMarks.positions(marking.passes) }

    var markPositions: CourseMarkPositions {
        CourseMarks.positions(marking.passes, on: CourseRoute.plan(kind: kind, courseMeters: path.last?.distance ?? 0, workoutMeters: measuredMeters))
    }

    func toggleMark(kind: CourseMarkKind, near coordinate: Coordinate, reach: Double = CourseMarksConstants.tapReachMeters) {
        guard !isLocked else { return }
        marking.toggle(kind, near: coordinate, reach: reach)
    }

    func loadCrossings(retrying: Bool = false) async {
        await marking.load(retrying: retrying)
    }
}
