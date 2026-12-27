import FITReader
import Foundation
import WorkoutAnalysis

enum WorkoutBarText {
    private typealias C = WorkoutBarConstants

    static func pace(_ averages: WorkoutBarAverages) -> String {
        averages.paceSeconds.map(WorkoutFormat.clock) ?? WorkoutDetailConstants.missingValue
    }

    static func value(_ bar: WorkoutBar) -> String {
        guard !bar.isMissing else { return WorkoutDetailConstants.missingValue }
        return WorkoutListModel.paceClock(metersPerSecond: bar.block.avgSpeed) ?? WorkoutDetailConstants.missingValue
    }

    static func sentence(_ bar: WorkoutBar) -> String {
        bar.name + C.nameSeparator + details(bar).joined(separator: C.separator)
    }

    static func details(_ bar: WorkoutBar) -> [String] {
        let heartRate = bar.block.avgHeartRate.map { String(format: C.heartRateFormat, $0) }
        guard !bar.isPause else { return [WorkoutListModel.clockText(bar.block.seconds), heartRate].compactMap { $0 } }
        guard !bar.isMissing else { return [C.notDone] }
        let done = bar.block.status == .incomplete ? "\(C.incomplete), \(WorkoutFormat.blockDistance(bar.block.distance))" : nil
        return [value(bar) + WorkoutConstants.paceUnit, done, target(bar), heartRate].compactMap { $0 }
    }

    static func target(_ bar: WorkoutBar) -> String? {
        guard let target = bar.target, let range = SessionEffortText.target(target) else { return nil }
        let excess = TargetFitBuilder.excess(bar.block)
        let isHeartRate = TargetFitBuilder.isHeartRate(target)
        switch bar.fit {
        case .none: return String(format: C.targetFormat, range)
        case .above: return isHeartRate ? String(format: C.heartRateAboveFormat, range) : String(format: C.fasterFormat, abs(excess), range)
        case .below: return isHeartRate ? String(format: C.heartRateBelowFormat, range) : String(format: C.slowerFormat, excess, range)
        case .onTarget:
            guard !isHeartRate, excess != 0 else { return String(format: C.onTargetFormat, range) }
            return String(format: excess < 0 ? C.onTargetFasterFormat : C.onTargetSlowerFormat, range, abs(excess))
        }
    }

    static func legend(_ bars: [WorkoutBar]) -> [WorkoutBarLegendItem] {
        func uses(_ fit: TargetFit, heartRate: Bool) -> Bool { bars.contains { $0.fit == fit && TargetFitBuilder.isHeartRate($0.target) == heartRate } }
        var items: [WorkoutBarLegendItem] = []
        if bars.contains(where: { $0.fit == .onTarget }) { items.append(WorkoutBarLegendItem(mark: .onTarget, text: C.legendOnTarget)) }
        if uses(.above, heartRate: false) { items.append(WorkoutBarLegendItem(mark: .above, text: C.legendFaster)) }
        if uses(.above, heartRate: true) { items.append(WorkoutBarLegendItem(mark: .above, text: C.legendHeartRateAbove)) }
        if uses(.below, heartRate: false) { items.append(WorkoutBarLegendItem(mark: .below, text: C.legendSlower)) }
        if uses(.below, heartRate: true) { items.append(WorkoutBarLegendItem(mark: .below, text: C.legendHeartRateBelow)) }
        if bars.contains(where: \.isPause) { items.append(WorkoutBarLegendItem(mark: .pause, text: C.legendPause)) }
        return items
    }

    static func hint(_ sections: [WorkoutSection]) -> String {
        let hasTarget = sections.contains { $0.bars.contains { $0.target.flatMap(SessionEffortText.target) != nil } }
        return String(format: hasTarget ? C.barHintFormat : C.barHintWithoutTargetFormat, touchNoun(sections))
    }

    static func noun(_ section: WorkoutSection) -> (single: String, plural: String) {
        switch section.kind {
        case .continuous, .free: (C.kilometer, C.kilometer)
        case .repeats where section.efforts.allSatisfy { $0.block.label.hasPrefix(WorkoutDetailConstants.repeatLabelPrefix) }:
            (BlockNamingConstants.repeatNoun, BlockNamingConstants.repeatPlural)
        case .warmup, .strides, .repeats, .single, .cooldown: (BlockNamingConstants.blockNoun, BlockNamingConstants.blockPlural)
        }
    }

    private static func touchNoun(_ sections: [WorkoutSection]) -> String {
        let nouns = Set(sections.filter(\.isMain).map { noun($0).single })
        return nouns.count == 1 ? nouns.first ?? C.bar : C.bar
    }

    static func detail(_ section: WorkoutSection) -> String? {
        let target = section.kind == .free ? nil : section.target.flatMap(SessionEffortText.target).map { String(format: C.targetDetailFormat, $0) }
        let parts = [target, section.efforts.count > 1 ? pauseDetail(section.pauses) : nil].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: C.detailSeparator)
    }

    static func sectionHint(_ sections: [WorkoutSection]) -> String {
        let nouns = Set(sections.filter(\.hasTiles).map { noun($0).single })
        return String(format: C.sectionHintFormat, nouns.count == 1 ? nouns.first ?? BlockNamingConstants.blockNoun : BlockNamingConstants.blockNoun)
    }

    private static func pauseDetail(_ pauses: [WorkoutBar]) -> String? {
        let durations = pauses.compactMap { $0.block.prescribed?.duration }
        guard let first = durations.first, durations.allSatisfy({ $0 == first }) else { return nil }
        switch first {
        case let .time(seconds): return String(format: pauses[0].block.prescribed?.intensity == .recovery ? C.jogDetailFormat : C.pauseDetailFormat, WorkoutListModel.clockText(seconds))
        case .distance: return BlockNaming.durationText(first).map { String(format: C.jogDetailFormat, $0) }
        case .open, .repeatSteps: return nil
        }
    }
}
