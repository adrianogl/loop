import GarminAPI
import Metrics
import SwiftUI
import LoopCore
import WorkoutAnalysis

struct PlannedShape: View {
    let steps: [PlannedStep]
    @Environment(\.planZones) private var zones

    var body: some View {
        let flat = steps.flatMap(\.flattened)
        let weights = flat.map(PlanText.weight)
        let total = max(weights.reduce(0, +), 1)
        GeometryReader { proxy in
            HStack(alignment: .bottom, spacing: 1.5) {
                ForEach(Array(flat.enumerated()), id: \.offset) { index, step in
                    let level = PlanText.level(step, zones: zones)
                    RoundedRectangle(cornerRadius: 2)
                        .fill(PlanText.intensityColor(level))
                        .frame(width: max(1.5, proxy.size.width * weights[index] / total - 1.5), height: proxy.size.height * Double(level) / 5)
                }
            }
            .frame(maxHeight: .infinity, alignment: .bottom)
        }
        .accessibilityHidden(true)
    }
}

struct PlannedStepsList: View {
    let steps: [PlannedStep]
    @Environment(\.planZones) private var zones

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(steps.enumerated()), id: \.offset) { index, step in
                if index > 0 { Divider().overlay(BrandColors.line) }
                if step.isStrides {
                    stridesRow(step)
                } else if step.children.isEmpty {
                    row(step, prefix: nil, repeated: false)
                } else {
                    ForEach(Array(step.children.enumerated()), id: \.offset) { childIndex, child in
                        row(
                            child, prefix: childIndex == 0 ? String(format: TodayConstants.planRepeatFormat, step.repeats) : nil,
                            repeated: step.repeats > 1
                        )
                    }
                }
            }
        }
    }

    private func row(_ step: PlannedStep, prefix: String?, repeated: Bool) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            RoundedRectangle(cornerRadius: 3).fill(BrandColors.zoneShade(PlanText.level(step, zones: zones))).frame(width: 10, height: 10)
            VStack(alignment: .leading, spacing: 2) {
                Text([prefix, TodayConstants.planStepNames[step.kind]].compactMap { $0 }.joined(separator: " "))
                    .font(.footnote)
                    .foregroundStyle(BrandColors.text)
                if let range = PlannedTimeEstimate.single(step) {
                    Text(RunTimeText.duration(range, repeated: repeated)).font(.caption).foregroundStyle(BrandColors.dim).monospacedDigit()
                }
            }
            Spacer()
            Text(PlanText.detail(step)).font(.footnote).foregroundStyle(BrandColors.dim).monospacedDigit()
            if let zones, let zone = zones.zone(step) {
                ZoneChip(zone: zone, band: zones.band(zone))
            }
        }
        .padding(.vertical, 6)
    }

    private func stridesRow(_ step: PlannedStep) -> some View {
        let work = step.children.first ?? step
        return HStack(alignment: .firstTextBaseline, spacing: 8) {
            RoundedRectangle(cornerRadius: 3).fill(BrandColors.zoneShade(PlanText.level(work, zones: zones))).frame(width: 10, height: 10)
            VStack(alignment: .leading, spacing: 2) {
                Text(PlanText.stridesTitle(step)).font(.footnote).foregroundStyle(BrandColors.text)
                Text(TodayConstants.stridesWalkBack).font(.caption).foregroundStyle(BrandColors.dim)
            }
            Spacer()
            Text(PlanText.target(work) ?? "").font(.footnote).foregroundStyle(BrandColors.dim).monospacedDigit()
            if let zones, let zone = zones.zone(work) {
                ZoneChip(zone: zone, band: zones.band(zone))
            }
        }
        .padding(.vertical, 6)
    }
}

struct TodayGarminPlanContent: View {
    let plan: PlannedWorkout

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(PlanText.title(plan.title)).font(.title3.weight(.bold)).foregroundStyle(BrandColors.text)
            if let single = PlanText.singleStep(plan.steps) {
                HStack(alignment: .firstTextBaseline) {
                    Text(single.name).font(.subheadline.weight(.semibold)).foregroundStyle(BrandColors.text)
                    Spacer()
                    Text(single.detail).font(.subheadline).foregroundStyle(BrandColors.dim).monospacedDigit()
                }
            } else {
                PlannedShape(steps: plan.steps).frame(height: TodayConstants.planShapeHeight)
                PlannedStepsList(steps: plan.steps)
                if plan.steps.contains(where: \.isStrides) {
                    Text(TodayConstants.stridesNote).font(.caption).foregroundStyle(BrandColors.dim).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }
}

enum PlanText {
    static func estimate(_ plan: PlannedWorkout, fallback: PaceBand?) -> String? {
        if let range = PlannedTimeEstimate.total(plan, fallback: fallback) {
            let time = RunTimeText.range(range)
            guard let meters = plan.estimatedMeters, meters > 0 else { return time }
            return String(format: RunTimeConstants.distanceAndTimeFormat, TodayText.decimal(meters / WorkoutConstants.metersPerKilometer, fractionDigits: 1), time)
        }
        guard let meters = plan.estimatedMeters, let seconds = plan.estimatedSeconds else { return nil }
        return String(format: TodayConstants.planEstimateFormat, TodayText.decimal(meters / WorkoutConstants.metersPerKilometer, fractionDigits: 1), WorkoutFormat.clock(seconds))
    }

    static func tomorrowLine(_ plan: PlannedWorkout, fallback: PaceBand?) -> String {
        TodayText.tomorrow(title(plan.title), detail: PlannedTimeEstimate.total(plan, fallback: fallback).map(RunTimeText.range))
    }

    static func stepsLine(_ steps: [PlannedStep]) -> String? {
        let parts = steps.compactMap { step -> String? in
            if step.repeats > 1, let work = step.children.first(where: { $0.kind == .active }) ?? step.children.first, let meters = work.meters {
                return String(format: TodayConstants.planRepeatStepFormat, step.repeats, [distance(meters), target(work)].compactMap { $0 }.joined(separator: " "))
            }
            guard step.children.isEmpty, let meters = step.meters, step.kind != .rest, step.kind != .recovery else { return nil }
            return [distance(meters), target(step)].compactMap { $0 }.joined(separator: " ")
        }
        return parts.isEmpty ? nil : parts.joined(separator: TodayConstants.planStepsSeparator)
    }

    static func stridesTitle(_ step: PlannedStep) -> String {
        String(format: TodayConstants.stridesTitleFormat, step.repeats, distance(step.children.first?.meters ?? 0))
    }

    static func stridesDetail(_ step: PlannedStep) -> String {
        ([TodayConstants.stridesWalkBack] + [step.children.first.flatMap(target)].compactMap { $0 })
            .joined(separator: TodayConstants.planDetailSeparator)
    }

    static func detail(_ step: PlannedStep) -> String {
        let parts = detailParts(step)
        return [parts.lead, parts.target].compactMap { $0 }.joined(separator: TodayConstants.planDetailSeparator)
    }

    static func detailParts(_ step: PlannedStep) -> (lead: String?, target: String?) {
        var parts: [String] = []
        if let seconds = step.seconds { parts.append(String(format: TodayConstants.planMinutesFormat, Int((seconds / 60).rounded()))) }
        if let meters = step.meters { parts.append(distance(meters)) }
        return (parts.isEmpty ? nil : parts.joined(separator: TodayConstants.planDetailSeparator), target(step))
    }

    static func target(_ step: PlannedStep) -> String? {
        switch step.target {
        case .pace(let fastest, let slowest): "\(WorkoutFormat.clock(fastest))–\(WorkoutFormat.clock(slowest))\(WorkoutConstants.paceUnit)"
        case .heartRate(let low, let high): String(format: TodayConstants.planHeartRateFormat, Int(low), Int(high))
        case .zone(let zone): String(format: TodayConstants.planZoneFormat, zone)
        case nil: nil
        }
    }

    static func distance(_ meters: Double) -> String {
        guard meters >= WorkoutConstants.metersPerKilometer else { return String(format: TodayConstants.planMetersFormat, Int(meters.rounded())) }
        let km = meters / WorkoutConstants.metersPerKilometer
        return String(format: TodayConstants.planKilometersFormat, TodayText.decimal(km, fractionDigits: km.rounded() == km ? 0 : 1))
    }

    static func title(_ title: String) -> String {
        let trimmed = title.replacingOccurrences(of: TodayConstants.planTitleDatePattern, with: "", options: [.regularExpression, .caseInsensitive])
            .trimmingCharacters(in: .whitespaces)
        return trimmed.isEmpty ? title : trimmed
    }

    static func singleStep(_ steps: [PlannedStep]) -> (name: String, detail: String)? {
        let flat = steps.flatMap(\.flattened)
        guard flat.count == 1, let step = flat.first, let meters = step.meters else { return nil }
        return (String(format: TodayConstants.planContinuousFormat, distance(meters)), target(step) ?? "")
    }

    static func shape(_ plan: PlannedWorkout) -> PlannedWorkoutShape {
        let hasRepeat = plan.steps.contains { $0.repeats > 1 || !$0.children.isEmpty }
        let activeBlocks = PlannedStep.activeBlocks(plan.steps)
        if hasRepeat || activeBlocks > 1 { return .intervals }
        let meters = plan.estimatedMeters ?? plan.steps.flatMap(\.flattened).compactMap(\.meters).reduce(0, +)
        return isLongRun(name: plan.title, distanceMeters: meters, goalKm: nil) ? .long : .continuous
    }

    static func level(_ step: PlannedStep, zones: PlanZones? = nil) -> Int {
        if case .zone(let zone) = step.target { return min(max(zone, 1), 5) }
        if let zones {
            return zones.zone(step) ?? TodayConstants.restLevel
        }
        return TodayConstants.planShapeLevels[step.kind] ?? 2
    }

    static func intensityColor(_ level: Int) -> Color {
        if level >= TodayConstants.planHardLevel { return BrandColors.intensityHard }
        if level >= TodayConstants.planModerateLevel { return BrandColors.intensityModerate }
        return BrandColors.intensityLight
    }

    static func weight(_ step: PlannedStep) -> Double {
        if let seconds = step.seconds { return seconds }
        guard let meters = step.meters else { return 60 }
        let pace: Double
        if case .pace(let fastest, let slowest) = step.target { pace = (fastest + slowest) / 2 } else { pace = TodayConstants.planShapeDefaultPace }
        return meters / WorkoutConstants.metersPerKilometer * pace
    }
}
