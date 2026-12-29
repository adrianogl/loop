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

    static func rows(_ workout: TrainerWorkout, route: CourseRoute, bands: [TrainerZoneBand], outside: Bool = false) -> [TrainerStepRow] {
        guard workout.steps.contains(where: { $0.course != nil }) else { return TrainerText.stepRows(workout) }
        let isHills = TrainerEngine.hillNeed(of: workout) != nil
        if outside, isHills { return outsideRows(workout, bands: bands) }
        let legs = Dictionary(grouping: workout.steps, by: { $0.course?.lap ?? 0 })
        var references: [CourseLegRole: [String]] = [:]
        var rows: [TrainerStepRow] = []
        for leg in legs.keys.sorted() {
            let steps = legs[leg] ?? []
            let isInRoute = route.legs.indices.contains(leg)
            let role = isInRoute ? route.legs[leg].role : steps.lazy.compactMap { $0.course?.role }.first ?? .lap
            let name = isInRoute ? CourseText.legName(leg, in: route) : isHills && leg == route.legs.count ? CourseText.typeName(.hills) : CourseText.roleName(role)
            if isInRoute, let reference = references[role], targets(steps) == reference {
                rows.append(TrainerStepRow(id: rows.count, kind: .steady, title: CourseText.legHeader(name, steps: nil), detail: "", isHeader: true))
                continue
            }
            references[role] = references[role] ?? targets(steps)
            let shown = steps.filter { !($0.isStrides && $0.kind == .recovery) }
            rows.append(TrainerStepRow(id: rows.count, kind: .steady, title: CourseText.legHeader(name, steps: shown.count), detail: "", isHeader: true))
            for step in shown {
                rows.append(row(step, in: workout, bands: bands, id: rows.count))
            }
        }
        return rows
    }

    private static func outsideRows(_ workout: TrainerWorkout, bands: [TrainerZoneBand]) -> [TrainerStepRow] {
        let shown = workout.steps.filter { !($0.isStrides && $0.kind == .recovery) }
        let series = shown.filter { $0.course != nil }
        var rows: [TrainerStepRow] = []
        for step in shown where step.course == nil {
            rows.append(row(step, in: workout, bands: bands, id: rows.count, isOutside: true))
        }
        rows.append(TrainerStepRow(
            id: rows.count, kind: .steady, title: CourseText.legHeader(CourseText.typeName(.hills), steps: series.count), detail: "", isHeader: true
        ))
        for step in series {
            rows.append(row(step, in: workout, bands: bands, id: rows.count))
        }
        return rows
    }

    private static func row(_ step: TrainerStep, in workout: TrainerWorkout, bands: [TrainerZoneBand], id: Int, isOutside: Bool = false) -> TrainerStepRow {
        if let rest = step.restSeconds, step.meters == 0 {
            return TrainerStepRow(id: id, kind: step.kind, title: TrainerText.stepTitle(step, in: workout), detail: WorkoutFormat.clock(rest))
        }
        let zone = TrainerZones.zone(step, in: workout)
        let band = zone.flatMap { zone in bands.first { $0.zone == zone } }
        let segment = isOutside
            ? CourseHillText.outsideSegment(meters: step.isStrides ? 0 : step.meters)
            : step.course.map { CourseText.segment($0, meters: step.isStrides ? 0 : step.meters) }
        let title: String
        if step.isStrides {
            title = [String(format: TodayConstants.stridesTitleFormat, step.repeats, TrainerText.distance(step.meters)), segment].compactMap { $0 }.joined(separator: " · ")
        } else if step.kind == .steady, !isOutside {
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
