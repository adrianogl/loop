import FITReader
import Foundation

extension CourseEditorModel {
    var canSaveSketch: Bool { hasDrawing && !isLocked }

    var hasUnsavedWork: Bool {
        guard hasDrawing else { return false }
        guard let sketch else { return true }
        return !snapshot(id: sketch.id, at: sketch.updatedAt).hasSameWork(as: sketch)
    }

    private var sketchedTaps: [CourseEditorTap] {
        taps.map { tap in
            var kept = tap
            if kind != .loop || tap.id != taps.last?.id { kept.closing = nil }
            if drawing.isStale(tap.id) { kept.leg = nil }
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
