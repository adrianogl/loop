import GarminAPI
import Insights
import LoopCore

enum StrengthDoneBuilder {
    private typealias T = StrengthPageText
    private typealias C = StrengthPageConstants

    static func content(_ input: StrengthDoneInput) -> StrengthDoneContent {
        let session = input.session
        let effort = session.effort.map(StrengthText.effortSentence)
        guard let plan = input.state.record?.plan ?? input.workout.map(StrengthPageBuilder.plan) else {
            return StrengthDoneContent(
                heading: StrengthPageHeading(title: StrengthText.doneNoMFIT, subtitle: effort, origin: StrengthText.noWorkoutLine),
                numbers: numbers(session, sets: [], heartFirst: false), compactColumns: C.compactColumnsWithoutSets, topics: [], exercisesTitle: "", exercisesNote: nil,
                showsFitLegend: false, groups: [], nextTitle: "", next: [], muscles: nil
            )
        }
        let blocks = input.workout?.blocks ?? []
        let record = input.state.record
        let isLive = record?.origin == .live
        let next = record.map { input.showsNext ? StrengthOverview.nextLoads(plan, done: $0.done) : [] } ?? []
        return StrengthDoneContent(
            heading: StrengthPageHeading(
                title: T.title(plan.title), subtitle: effort,
                origin: T.doneOrigin(plan.source, hasSets: record != nil, isGarminActivity: session.id > 0)
            ),
            numbers: numbers(session, sets: record.map { setNumbers($0, input: input) } ?? [], heartFirst: record != nil),
            compactColumns: record == nil ? C.compactColumnsWithoutSets : C.compactColumnsWithSets,
            topics: record.map { StrengthTopicBuilder.topics($0, minutes: session.minutes, previousBest: input.previousBest, next: next) } ?? [],
            exercisesTitle: record == nil ? T.plannedExercisesTitle : T.exercisesTitle,
            exercisesNote: note(input.state),
            showsFitLegend: record != nil,
            groups: StrengthPageBuilder.groups(
                plan, blocks: blocks, done: record?.done, day: session.day.iso, bodyweightKeys: input.bodyweightKeys, knowsBodyweight: isLive
            ),
            nextTitle: T.nextTitle(plan.title),
            next: nextRows(next, plan: plan),
            muscles: StrengthPageBuilder.muscles(plan, blocks: blocks, done: record?.done)
        )
    }

    private static func numbers(_ session: StrengthSession, sets: [DSStatItem], heartFirst: Bool) -> [DSStatItem] {
        let duration = session.minutes.map { DSStatItem(value: T.minutes($0), caption: T.duration) }
        let effort = session.effort.map { DSStatItem(value: T.effortValue($0), caption: T.effort) }
        let heart = [
            session.averageHR.map { DSStatItem(value: "\($0)", caption: T.averageHR) }, session.maxHR.map { DSStatItem(value: "\($0)", caption: T.maxHR) },
        ].compactMap { $0 }
        return [duration].compactMap { $0 } + sets + (heartFirst ? heart + [effort].compactMap { $0 } : [effort].compactMap { $0 } + heart)
    }

    private static func setNumbers(_ record: StrengthSetsRecord, input: StrengthDoneInput) -> [DSStatItem] {
        let volume = record.unmatched > 0 ? nil : StrengthOverview.doneVolume(
            record.plan, done: record.done, trustsPlannedBodyweight: record.origin == .live, bodyweightKeys: input.bodyweightKeys
        )
        return [
            DSStatItem(value: T.setsDone(record.done.values.reduce(0) { $0 + $1.count }, record.plan.totalSets), caption: T.sets),
            volume.map { DSStatItem(value: T.kilograms($0), caption: T.volume) },
        ].compactMap { $0 }
    }

    private static func note(_ state: StrengthSetsState) -> String? {
        switch state {
        case .loading: T.loadingSets
        case .failed: T.failedSets
        case .none: T.missingSets
        case .recorded(let record): record.unmatched > 0 ? T.unmatched(record.unmatched) : nil
        }
    }

    private static func nextRows(_ loads: [LiveStrengthNextLoad], plan: LiveStrengthPlan) -> [StrengthNextRow] {
        guard !loads.isEmpty else { return [] }
        var seen: Set<String> = []
        var rows = loads.filter { seen.insert($0.loadKey).inserted }.map { load in
            let value = StrengthText.weightLabel(load.next)
            return StrengthNextRow(
                id: load.loadKey, name: load.name, value: value + " " + (load.rises ? T.risingMark : T.steadyMark),
                label: "\(load.name), \(value), \(load.rises ? "sobe" : "mantém")"
            )
        }
        if plan.blocks.flatMap(\.exercises).contains(where: { !seen.contains($0.loadKey) }) {
            rows.append(StrengthNextRow(id: T.otherExercises, name: T.otherExercises, value: T.unchanged, label: "\(T.otherExercises), \(T.unchanged)"))
        }
        return rows
    }
}
