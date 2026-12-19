import Foundation
import LoopCore

private typealias C = PlanRunAnalysisConstants

public enum PlanRunAnalyses {
    public static func frozen(
        _ history: TrainerHistory, stored: [PlanRunAnalysis], analyzedFrom: Day, since: Day, now: Date
    ) -> (history: TrainerHistory, stored: [PlanRunAnalysis]) {
        var byId = Dictionary(stored.filter { $0.day >= since }.map { ($0.activityId, $0) }, uniquingKeysWith: latest)
        for run in history.runs where run.day >= analyzedFrom && run.day >= since {
            let fresh = PlanRunAnalysis(run: run, analyzedAt: now)
            guard let kept = byId[run.activityId] else {
                byId[run.activityId] = fresh
                continue
            }
            if fresh.computedVersion > kept.computedVersion || (!kept.sameResult(as: fresh) && fresh.filledFields >= kept.filledFields) {
                byId[run.activityId] = fresh
            }
        }
        var result = history
        result.runs = history.runs.map { run in
            guard run.day < analyzedFrom, let kept = byId[run.activityId] else { return run }
            var copy = run
            copy.fadeKm = kept.fadeKm
            copy.pauses = kept.pauses
            copy.firstPauseKm = kept.firstPauseKm
            copy.activeOnTarget = kept.activeOnTarget
            copy.activeTotal = kept.activeTotal
            copy.activeOnTargetMeters = kept.activeOnTargetMeters
            copy.activeMeters = kept.activeMeters
            return copy
        }
        return (result, byId.values.sorted { ($0.day, $0.activityId) < ($1.day, $1.activityId) })
    }

    public static func decoded(_ entries: [String]) -> [PlanRunAnalysis] {
        let decoder = JSONDecoder()
        let items = entries.sorted().compactMap { $0.data(using: .utf8).flatMap { try? decoder.decode(PlanRunAnalysis.self, from: $0) } }
        return Dictionary(items.map { ($0.activityId, $0) }, uniquingKeysWith: latest).values.sorted { $0.activityId < $1.activityId }
    }

    private static func latest(_ first: PlanRunAnalysis, _ second: PlanRunAnalysis) -> PlanRunAnalysis {
        if first.computedVersion != second.computedVersion { return second.computedVersion > first.computedVersion ? second : first }
        return (second.analyzedAt ?? .distantPast) > (first.analyzedAt ?? .distantPast) ? second : first
    }

    public static func encoded(_ items: [PlanRunAnalysis]) -> [String] {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        return items.compactMap { (try? encoder.encode($0)).flatMap { String(data: $0, encoding: .utf8) } }
    }

    public static func ceilings(_ entries: [String]) -> [Day: PlanHeartRateCeiling] {
        let pairs = entries.sorted().compactMap { entry -> (Day, PlanHeartRateCeiling)? in
            let parts = entry.components(separatedBy: C.ceilingSeparator)
            guard parts.count == 2 || parts.count == 3, let day = Day(iso: parts[0]), let bpm = Int(parts[1]) else { return nil }
            let seconds = parts.count == 3 ? Double(parts[2]) : 0
            guard let seconds else { return nil }
            return (day, PlanHeartRateCeiling(bpm: bpm, seenAt: Date(timeIntervalSince1970: seconds)))
        }
        return Dictionary(pairs) { first, second in second.seenAt > first.seenAt ? second : first }
    }

    public static func ceilingEntries(_ ceilings: [Day: PlanHeartRateCeiling]) -> [String] {
        ceilings.sorted { $0.key < $1.key }.map {
            [$0.key.iso, String($0.value.bpm), String(Int($0.value.seenAt.timeIntervalSince1970))].joined(separator: C.ceilingSeparator)
        }
    }

    public static func recording(
        _ ceilings: [Day: PlanHeartRateCeiling], current: Int?, week: Day, since: Day, now: Date
    ) -> [Day: PlanHeartRateCeiling] {
        var result = ceilings.filter { $0.key >= since }
        if let current, result[week]?.bpm != current { result[week] = PlanHeartRateCeiling(bpm: current, seenAt: now) }
        return result
    }
}

private extension PlanRunAnalysis {
    var computedVersion: Int { version ?? 0 }

    var filledFields: Int {
        [fadeKm, pauses, firstPauseKm, activeOnTarget, activeTotal].compactMap { $0 }.count + [activeOnTargetMeters, activeMeters].compactMap { $0 }.count
    }

    func sameResult(as other: PlanRunAnalysis) -> Bool {
        fadeKm == other.fadeKm && pauses == other.pauses && firstPauseKm == other.firstPauseKm
            && activeOnTarget == other.activeOnTarget && activeTotal == other.activeTotal
            && activeOnTargetMeters == other.activeOnTargetMeters && activeMeters == other.activeMeters
    }
}
