import Foundation
import Insights
import LoopCore

enum TrainerPlanReviewBuilder {
    private typealias T = TrainerPlanReviewText
    private typealias P = TrainerCyclePlanText

    static func qualityCount(_ plan: TrainerPlan) -> Int {
        guard let first = plan.firstDay else { return 0 }
        return plan.workouts.filter { $0.day >= first && ($0.kind == .threshold || $0.kind == .vo2max) }.count
    }

    static func stats(_ plan: TrainerPlan) -> [DSStatItem] {
        let weeks = plan.ownWeeks
        let long = plan.workouts.filter { $0.kind == .long }.map(\.totalMeters).max() ?? weeks.map(\.longMeters).max() ?? 0
        return [
            DSStatItem(value: P.wholeKilometers(weeks.map(\.plannedMeters).reduce(0, +)), caption: T.total),
            DSStatItem(value: P.wholeKilometers(weeks.map(\.plannedMeters).max() ?? 0), caption: T.largestWeek),
            DSStatItem(value: P.kilometers(long), caption: T.largestLong),
            DSStatItem(value: "\(qualityCount(plan))", caption: T.qualityCount),
        ]
    }

    static func phases(_ plan: TrainerPlan) -> [TrainerReviewPhase] {
        let weeks = plan.ownWeeks.sorted { $0.index < $1.index }
        let rows = Dictionary(uniqueKeysWithValues: self.weeks(plan).map { ($0.id, $0) })
        var groups: [[TrainerWeek]] = []
        for week in weeks {
            if groups.last?.last?.phase == week.phase { groups[groups.count - 1].append(week) } else { groups.append([week]) }
        }
        return groups.compactMap { group in
            guard let first = group.first, let last = group.last else { return nil }
            return TrainerReviewPhase(
                id: first.index, name: P.phaseName(first.phase, focus: plan.cycle?.focus), range: T.weekRange(first.index, last.index),
                text: plan.cycle.flatMap { P.phaseText(first.phase, cycle: $0, hills: plan.hills) }, weeks: group.compactMap { rows[$0.index] }
            )
        }
    }

    static func weeks(_ plan: TrainerPlan) -> [TrainerReviewWeek] {
        let summaries = Dictionary(uniqueKeysWithValues: TrainerEngine.cycleSummaries(plan).map { ($0.week.index, $0) })
        let last = plan.ownWeeks.map(\.index).max()
        return plan.ownWeeks.sorted { $0.index < $1.index }.map { week in
            let end = week.start.adding(days: TrainerConstants.weekdayCount - 1)
            let workouts = plan.workouts.filter { $0.day >= week.start && $0.day <= end }
            var sessions = summaries[week.index]?.sessions ?? workouts.filter { $0.kind == .threshold || $0.kind == .vo2max }.map(\.title)
            if let hillRun = summaries[week.index]?.hillRun { sessions.append(hillRun) }
            let long = workouts.first { $0.kind == .long }?.totalMeters ?? (plan.target.date.map { $0 >= week.start && $0 <= end } == true ? 0 : week.longMeters)
            var details: [String] = []
            if long > 0 {
                details.append([T.long(long), summaries[week.index]?.strongLong.map(T.strongLong)].compactMap { $0 }.joined(separator: ", "))
            }
            if let race = workouts.first(where: { $0.kind == .race }) { details.append(race.title) }
            if week.isRecovery { details.append(T.lightWeek) }
            if let cycle = plan.cycle, TrainerEngine.isPartialWeek(week.index, of: cycle.weeks) { details.append(T.partialMark) }
            if week.index == last, plan.cycle != nil { details.append(T.completeReview) }
            return TrainerReviewWeek(
                id: week.index, title: "S\(week.index)", start: P.date(week.start),
                sessions: sessions.isEmpty ? T.easyOnly : sessions.joined(separator: "\n"),
                detail: details.joined(separator: P.separator), value: P.wholeKilometers(week.plannedMeters)
            )
        }
    }

    static func partials(_ plan: TrainerPlan) -> [TrainerReviewLane] {
        guard let cycle = plan.cycle, let first = plan.firstDay else { return [] }
        return (1...cycle.weeks).filter { TrainerEngine.isPartialWeek($0, of: cycle.weeks) }.map { week in
            TrainerReviewLane(
                title: T.partialReview, value: T.reviewDay(week: week, day: first.adding(days: week * TrainerConstants.weekdayCount - 1)), detail: T.partialDetail
            )
        }
    }

    static func firstWeek(_ plan: TrainerPlan) -> [TrainerReviewLane] {
        guard let first = plan.firstDay else { return [] }
        return (0..<TrainerConstants.weekdayCount).compactMap { offset in
            let day = first.adding(days: offset)
            guard let workout = plan.workouts.first(where: { $0.day == day }) else { return nil }
            return TrainerReviewLane(
                title: "\(TrainerPlanPageText.capitalized(TrainerText.weekdayShort(day)))\(P.separator)\(name(workout))",
                value: workout.totalMeters > 0 ? P.kilometers(workout.totalMeters) : ""
            )
        }
    }

    private static func name(_ workout: TrainerWorkout) -> String {
        switch workout.variant {
        case .mediumLong?: TrainerCycleText.keyMediumLong
        case .shortReps?: TrainerText.shortRepsName
        case .hills?: TrainerHillsText.section
        case .hillSprints?: TrainerHillsText.runName
        default: TrainerText.kindName(workout.kind)
        }
    }

    static func paces(_ plan: TrainerPlan) -> [TrainerReviewLane] {
        func lane(_ title: String, _ matches: (TrainerWorkout) -> Bool) -> TrainerReviewLane? {
            T.pace(plan.workouts.filter { matches($0) && $0.paceLow != nil }).map { TrainerReviewLane(title: title, value: $0) }
        }
        return [
            lane(TrainerText.kindName(.easy)) { $0.kind == .easy && $0.variant == nil },
            lane(TrainerText.kindName(.long)) { $0.kind == .long },
            lane(TrainerText.kindName(.threshold)) { $0.kind == .threshold && $0.variant != .referencePace },
            lane(TrainerText.kindName(.vo2max)) { $0.kind == .vo2max && $0.variant != .shortReps },
            lane(TrainerText.shortRepsName) { $0.variant == .shortReps },
            lane(TrainerText.referencePaceName) { $0.variant == .referencePace },
        ].compactMap { $0 }
    }
}
