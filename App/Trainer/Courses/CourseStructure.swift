import Foundation
import Insights
import Metrics
import LoopCore
import WorkoutAnalysis

enum CourseStructure {
    static func bars(_ steps: [TrainerStep]) -> [TrainerShapeBar] {
        var bars: [TrainerShapeBar] = []
        for step in steps {
            for _ in 0..<max(step.repeats, 1) {
                let isRest = step.restSeconds != nil && step.meters == 0
                bars.append(TrainerShapeBar(id: bars.count, kind: step.kind, meters: step.meters, isRest: isRest, course: step.course?.kind))
            }
        }
        return bars
    }

    static func rows(_ workout: TrainerWorkout, kind: CourseKind, bands: [TrainerZoneBand]) -> [TrainerStepRow] {
        let laps = Dictionary(grouping: workout.steps, by: { $0.course?.lap ?? 0 })
        let order = laps.keys.sorted()
        let total = order.count
        guard total > 0 else { return [] }
        let reference = laps[order[0]] ?? []
        var rows: [TrainerStepRow] = []
        for lap in order {
            let steps = laps[lap] ?? []
            if lap != order[0], kind == .loop, targets(steps) == targets(reference) {
                rows.append(TrainerStepRow(id: rows.count, kind: .steady, title: CourseText.lapHeader(lap, of: total, kind: kind, steps: nil), detail: "", isHeader: true))
                continue
            }
            let shown = steps.filter { !($0.isStrides && $0.kind == .recovery) }.count
            rows.append(TrainerStepRow(id: rows.count, kind: .steady, title: CourseText.lapHeader(lap, of: total, kind: kind, steps: shown), detail: "", isHeader: true))
            for step in steps where !(step.isStrides && step.kind == .recovery) {
                rows.append(row(step, in: workout, bands: bands, id: rows.count))
            }
        }
        return rows
    }

    private static func row(_ step: TrainerStep, in workout: TrainerWorkout, bands: [TrainerZoneBand], id: Int) -> TrainerStepRow {
        if let rest = step.restSeconds, step.meters == 0 {
            return TrainerStepRow(id: id, kind: step.kind, title: TrainerText.stepTitle(step, in: workout), detail: WorkoutFormat.clock(rest))
        }
        let zone = TrainerZones.zone(step, in: workout)
        let band = zone.flatMap { zone in bands.first { $0.zone == zone } }
        let segment = step.course.map { CourseText.segment($0, meters: step.isStrides ? 0 : step.meters) }
        let title: String
        if step.isStrides {
            title = [String(format: TodayConstants.stridesTitleFormat, step.repeats, TrainerText.distance(step.meters)), segment].compactMap { $0 }.joined(separator: " · ")
        } else if step.kind == .steady {
            title = segment ?? TrainerText.distance(step.meters)
        } else {
            title = [TrainerText.stepTitle(step, in: workout), segment].compactMap { $0 }.joined(separator: " · ")
        }
        return TrainerStepRow(
            id: id, kind: step.kind, title: title, detail: pace(step), subtitle: step.isStrides ? PlanText.stridesPause(workout.steps.first { $0.isStrides && $0.kind == .recovery }?.restSeconds) : subtitle(step, band: band),
            course: step.course?.kind
        )
    }

    private static func subtitle(_ step: TrainerStep, band: TrainerZoneBand?) -> String? {
        let duration = RunTimeText.duration(meters: step.meters, paceLow: step.paceLow, paceHigh: step.paceHigh, repeated: step.repeats > 1)
        let parts = [CourseText.heartRate(band), duration].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: TodayConstants.planDetailSeparator)
    }

    private static func pace(_ step: TrainerStep) -> String {
        (TrainerText.paceRange(low: step.paceLow, high: step.paceHigh) ?? "").replacingOccurrences(of: CourseConstants.paceSuffix, with: "")
    }

    private static func targets(_ steps: [TrainerStep]) -> [String] {
        steps.map { step in
            "\(step.kind.rawValue)|\(Int((step.meters / CourseConstants.sameTargetMeters).rounded()))|\(Int((step.paceLow ?? 0).rounded()))|\(Int((step.paceHigh ?? 0).rounded()))|\(step.course?.kind.rawValue ?? "")|\(step.restSeconds ?? 0)"
        }
    }
}
