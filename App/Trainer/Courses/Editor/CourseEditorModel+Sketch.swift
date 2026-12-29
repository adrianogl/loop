import FITReader
import Foundation

extension CourseEditorModel {
    var canSaveSketch: Bool { canUndo && !isLocked }

    var hasUnsavedWork: Bool {
        guard canUndo else { return false }
        guard let sketch else { return true }
        return !snapshot(id: sketch.id, at: sketch.updatedAt).hasSameWork(as: sketch)
    }

    private var sketchedTaps: [CourseEditorTap] {
        taps.map { tap in
            guard kind != .loop || tap.id != taps.last?.id else { return tap }
            var kept = tap
            kept.closing = nil
            return kept
        }
    }

    func snapshot(id: String, at now: Date) -> CourseSketch {
        CourseSketch(
            id: id, name: name, kind: kind, isFreehand: isFreehand, isMarking: phase == .marking, binding: binding, taps: sketchedTaps,
            marks: marking.draft.sketch, meters: isRouting ? nil : measuredMeters, updatedAt: now
        )
    }
}
