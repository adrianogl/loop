import FITReader
import Foundation
import LoopCore
import WorkoutAnalysis

enum WorkoutChartText {
    private typealias C = WorkoutChartConstants

    static func mains(_ sections: [WorkoutSection]) -> [WorkoutSection] {
        sections.filter { $0.isMain && !$0.efforts.allSatisfy(\.isMissing) }
    }

    static func paceTargets(_ sections: [WorkoutSection]) -> WorkoutPaceTarget? {
        let targets = mains(sections).compactMap(paceTarget)
        guard let fast = targets.map(\.fast).min(), let slow = targets.map(\.slow).max() else { return nil }
        return WorkoutPaceTarget(fast: fast, slow: slow)
    }

    static func paceTarget(_ section: WorkoutSection) -> WorkoutPaceTarget? {
        guard case let .speed(low, high)? = section.target, low > 0, high > 0 else { return nil }
        return WorkoutPaceTarget(fast: WorkoutConstants.metersPerKilometer / high, slow: WorkoutConstants.metersPerKilometer / low)
    }

    static func heartRateTarget(_ section: WorkoutSection) -> ClosedRange<Int>? {
        guard case let .heartRateBpm(low, high)? = section.target, low > 0, high >= low else { return nil }
        return low ... high
    }

    static func easyHeartRate(_ blocks: [WorkoutBlock], workoutName: String?, zones: HeartRateZones?) -> ClosedRange<Int>? {
        guard let noun = BlockNaming.workoutNoun(blocks, workoutName: workoutName), C.easyNouns.contains(noun.text),
              let floors = zones?.floors, floors.count > C.easyZone, floors[C.easyZone] > floors[C.easyZone - 1] else { return nil }
        return floors[C.easyZone - 1] ... floors[C.easyZone] - 1
    }

    static func heartRateBand(_ section: WorkoutSection, easyHeartRate: ClosedRange<Int>?) -> ClosedRange<Int>? {
        TargetFitBuilder.isHeartRate(section.target) ? heartRateTarget(section) : easyHeartRate
    }

    static func labels(_ section: WorkoutSection, easyHeartRate: ClosedRange<Int>?) -> WorkoutChartLabels {
        let noun = section.kind == .repeats ? WorkoutBarText.noun(section).plural : nil
        func named(_ value: String, plain: String, of format: String) -> String {
            noun.map { String(format: format, $0, value) } ?? String(format: plain, value)
        }
        let isHeartRate = TargetFitBuilder.isHeartRate(section.target)
        let target = section.target.flatMap(SessionEffortText.target).map { named($0, plain: C.targetFormat, of: C.targetOfFormat) }
        return WorkoutChartLabels(
            target: paceTarget(section) == nil ? nil : target,
            average: section.averages.paceSeconds.map { named(WorkoutFormat.clock($0), plain: C.averageFormat, of: C.averageOfFormat) },
            heartRateBand: isHeartRate ? target : easyHeartRate.map { String(format: C.zoneBandFormat, $0.lowerBound, $0.upperBound) },
            heartRateAverage: section.averages.heartRate.map { named("\($0)", plain: C.averageFormat, of: C.averageOfFormat) },
            isHeartRateTarget: isHeartRate
        )
    }

    static func partLabels(_ section: WorkoutSection, metric: WorkoutBarMetric) -> [String] {
        switch metric {
        case .pace:
            guard paceTarget(section) != nil, let range = section.target.flatMap(SessionEffortText.target) else { return [] }
            return [String(format: C.targetFormat, range), range]
        case .heartRate:
            return section.averages.heartRate.map { [String(format: C.averageFormat, "\($0)"), "\($0)"] } ?? []
        }
    }

    static func groupTitles(_ group: WorkoutChartGroup, showsAverage: Bool) -> [String] {
        guard showsAverage, let pace = group.averagePace else { return [group.title] }
        return [group.title + WorkoutBarConstants.detailSeparator + WorkoutFormat.clock(pace), group.title]
    }

    static func result(_ sections: [WorkoutSection]) -> WorkoutChartResult? {
        let mains = mains(sections)
        guard !mains.isEmpty else { return nil }
        let scope = scope(mains)
        var sentences = [lead(scope, mains: mains)]
        if let scope {
            sentences += [outliers(scope), missing(scope.efforts), heartRate(scope, mains: mains)]
        } else {
            sentences += mains.enumerated().map { partOutliers($0.element, index: $0.offset) }
            sentences += [missing(mains.flatMap(\.efforts)), partsHeartRate(mains)]
        }
        let present = sentences.compactMap { $0 }
        guard let first = present.first else { return nil }
        return WorkoutChartResult(lead: first, rest: present.dropFirst().joined(separator: " "))
    }

    private static func scope(_ mains: [WorkoutSection]) -> WorkoutChartScope? {
        if mains.count == 1 { return scope(mains[0]) }
        if mains.allSatisfy({ $0.kind == .repeats }) {
            let nouns = mains.map { WorkoutBarText.noun($0) }
            guard nouns.allSatisfy({ $0.single == nouns[0].single }) else { return nil }
            return WorkoutChartScope(efforts: mains.flatMap(\.efforts).sorted { $0.id < $1.id }, noun: nouns[0], isOrdinal: true) { lowercased($0.name) }
        }
        guard mains.allSatisfy({ $0.efforts.count == 1 }) else { return nil }
        let efforts = mains.flatMap(\.efforts).sorted { $0.id < $1.id }
        return WorkoutChartScope(efforts: efforts, noun: (BlockNamingConstants.blockNoun, BlockNamingConstants.blockPlural), isOrdinal: true) { bar in
            String(format: WorkoutBarConstants.blockFormat, (efforts.firstIndex { $0.id == bar.id } ?? 0) + 1)
        }
    }

    private static func scope(_ section: WorkoutSection) -> WorkoutChartScope {
        let isRepeats = section.kind == .repeats
        return WorkoutChartScope(efforts: counted(section), noun: WorkoutBarText.noun(section), isOrdinal: isRepeats) { isRepeats ? $0.shortName : lowercased($0.name) }
    }

    private static func counted(_ section: WorkoutSection) -> [WorkoutBar] {
        guard section.kind == .continuous || section.kind == .free else { return section.efforts }
        let whole = section.efforts.filter { $0.number != nil }
        return whole.isEmpty ? section.efforts : whole
    }

    private static func lead(_ scope: WorkoutChartScope?, mains: [WorkoutSection]) -> String? {
        let efforts = scope?.efforts ?? mains.flatMap(counted)
        let isKilometers = mains.allSatisfy { $0.kind == .continuous || $0.kind == .free }
        let noun = scope?.noun ?? (isKilometers ? (WorkoutBarConstants.kilometer, WorkoutBarConstants.kilometer) : (BlockNamingConstants.stretchNoun, BlockNamingConstants.stretchPlural))
        let targeted = efforts.filter { $0.fit != .none }
        guard !targeted.isEmpty else {
            return mains.count == 1 ? mains[0].averages.paceSeconds.map { String(format: C.averagePaceFormat, WorkoutFormat.clock($0)) } : nil
        }
        let onTarget = targeted.filter { $0.fit == .onTarget }.count
        guard efforts.count > 1 else { return onTarget == 1 ? C.singleOnTarget : WorkoutBarText.target(targeted[0]).map { BlockNaming.capitalized($0) + "." } }
        if onTarget == efforts.count { return String(format: C.allFormat, onTarget, noun.plural) }
        return onTarget == 0 ? String(format: C.noneFormat, noun.single) : String(format: C.someFormat, onTarget, efforts.count, noun.plural)
    }

    private static func outliers(_ scope: WorkoutChartScope) -> String? {
        let off = scope.efforts.filter { $0.fit == .above || $0.fit == .below }
        guard scope.efforts.count > 1, !off.isEmpty, !off.contains(where: { TargetFitBuilder.isHeartRate($0.target) }) else { return nil }
        guard off.count <= C.listedOutliers else {
            let faster = off.filter { $0.fit == .above }.count
            let slower = off.count - faster
            let parts = [faster > 0 ? count(faster, C.fasterCount) : nil, slower > 0 ? count(slower, C.slowerCount) : nil].compactMap { $0 }
            return parts.joined(separator: " \(BlockNamingConstants.and) ") + "."
        }
        let names = off.map(scope.name)
        let seconds = off.map { abs(TargetFitBuilder.excess($0.block)) }
        let first = String(format: off[0].fit == .above ? C.fasterFormat : C.slowerFormat, "\(C.article) \(names[0])", seconds[0])
        guard off.count > 1 else { return first + "." }
        let next = String(format: off[1].fit == .above ? C.nextFasterFormat : C.nextSlowerFormat, "\(C.article.lowercased()) \(names[1])", seconds[1])
        return "\(first) \(BlockNamingConstants.and) \(next)."
    }

    private static func partOutliers(_ section: WorkoutSection, index: Int) -> String? {
        let own = scope(section)
        let text = own.efforts.count == 1
            ? own.efforts.first { $0.fit == .above || $0.fit == .below }.flatMap(WorkoutBarText.target).map { $0 + "." }
            : outliers(own).map(lowercased)
        return text.map { String(format: C.partFormat, index + 1, section.chartTitle, $0) }
    }

    private static func missing(_ efforts: [WorkoutBar]) -> String? {
        let missing = efforts.filter(\.isMissing).count
        return missing > 0 && efforts.count > 1 ? count(missing, C.missingCount) + "." : nil
    }

    private static func heartRate(_ scope: WorkoutChartScope, mains: [WorkoutSection]) -> String? {
        let measured = scope.efforts.enumerated().filter { !$0.element.isMissing && $0.element.block.avgHeartRate != nil }
        guard let first = measured.first, let last = measured.last, first.offset != last.offset, let from = first.element.block.avgHeartRate,
              let to = last.element.block.avgHeartRate else {
            return mains.count == 1 ? mains[0].averages.heartRate.map { String(format: C.singleHeartRateFormat, $0) } : nil
        }
        guard from != to else { return String(format: C.steadyHeartRateFormat, from) }
        let format = scope.isOrdinal ? C.firstOrdinalFormat : C.firstKilometerFormat
        let ending = scope.isOrdinal && last.offset == scope.efforts.count - 1 ? C.last : String(format: format, last.offset + 1)
        return String(format: C.heartRateRangeFormat, from, String(format: format, first.offset + 1), to, ending)
    }

    private static func partsHeartRate(_ mains: [WorkoutSection]) -> String? {
        guard let from = mains.first?.averages.heartRate, let to = mains.last?.averages.heartRate else { return nil }
        return from == to ? String(format: C.steadyHeartRateFormat, from) : String(format: C.heartRateRangeFormat, from, C.firstPart, to, C.lastPart)
    }

    private static func lowercased(_ text: String) -> String {
        text.prefix(1).lowercased() + text.dropFirst()
    }

    private static func count(_ value: Int, _ formats: (String, String)) -> String {
        String(format: value == 1 ? formats.0 : formats.1, value)
    }
}
