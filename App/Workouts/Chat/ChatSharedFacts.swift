import Foundation
import Insights
import LoopCore
import Metrics
import WorkoutAnalysis

enum ChatSharedFacts {
    private typealias C = ChatSharingConstants

    static func shared(_ facts: [SharedFact], history: SharedHistory) -> [String]? {
        func usesRuns(_ fact: SharedFact) -> Bool {
            fact.history.contains { if case .runs = $0 { true } else { false } }
        }
        let shared = facts.filter(history.shares)
        guard shared.contains(where: usesRuns) || !facts.contains(where: usesRuns) else { return nil }
        return shared.map(\.text)
    }

    static func clean(_ facts: [SharedFact?], hiding secrets: [String?]) -> [SharedFact] {
        let secrets = secrets.compactMap { $0 }.filter { !$0.isEmpty }
        return facts.compactMap { $0 }.filter { fact in
            !fact.text.isEmpty && !secrets.contains { fact.text.localizedStandardContains($0) }
                && fact.text.range(of: C.privatePattern, options: [.regularExpression, .caseInsensitive]) == nil
        }
    }

    static func goals(_ goals: [GoalSnapshot]) -> [String] {
        goals.map { "\(GoalsText.title($0))." }
    }

    static func planned(_ input: BriefingInput, history: SharedHistory) -> [String] {
        let input = shareable(input, history: history)
        let briefing = PlannedBriefingBuilder.briefing(input)
        var facts: [String?] = [C.planned, C.plannedKinds[briefing.kind], briefing.summary] + briefing.stats.map { "\($0.label): \($0.value)." }
        facts += briefing.phases.map { phase in
            [phase.when + (phase.length.map { " (\($0))" } ?? "") + ": \(phase.title)", phase.detail].filter { !$0.isEmpty }.joined(separator: ". ")
        }
        facts += briefing.reps.map { rep in "\(rep.label): " + [rep.pace, rep.heartRate, rep.note].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: C.itemSeparator) + "." }
        facts += [briefing.repsNote, briefing.expectationNote] + briefing.expectations.map { "\($0.label): \($0.value)." }
        facts += (briefing.attention + briefing.planB).map { "\($0.title). \($0.detail)" }
        facts.append(input.gel.map(GelPlanText.fact))
        if input.weekPlannedKm > 0 {
            facts.append(String(format: C.weekFormat, TodayText.decimal(input.weekDoneKm, fractionDigits: 1), TodayText.decimal(input.weekPlannedKm, fractionDigits: 1)))
        }
        facts += [input.daysSinceHard.map { String(format: C.hardFormat, $0) }, input.race.map { String(format: C.raceDaysFormat, $0.days) }]
        facts += input.similar.prefix(C.similarRuns).map { run in
            String(format: C.similarFormat, run.day.days(until: input.today), TodayText.decimal(run.kilometers, fractionDigits: 1), WorkoutFormat.clock(run.paceSecondsPerKm))
                + (run.isHeartRateComparable ? run.averageHeartRate.map { String(format: C.similarHeartRateFormat, Int($0.rounded())) } ?? "" : "") + "."
        }
        return clean((facts + goals(input.goals)).map { SharedFact.make($0) }, hiding: [input.race?.name, input.course?.name]).map(\.text)
    }

    private static func shareable(_ input: BriefingInput, history: SharedHistory) -> BriefingInput {
        let day = Day(iso: input.plan.day) ?? input.today
        let sharesWeek = history.sharesRuns(since: day.weekStart)
        let sharesBlock = input.race.map { history.sharesRuns(since: input.today.adding(days: $0.days - PlannedBriefingLoaderConstants.blockDays)) } ?? true
        let sharesPrediction = history.sharesRuns(since: CalculationHistory.predictionStart(on: input.today))
        let sharesFade = input.gel?.fade.map { history.sharesRuns(since: $0.day, until: $0.day) } ?? true
        var plan = input.plan
        if input.loop != nil, !sharesPrediction { plan.estimatedSeconds = nil }
        return BriefingInput(
            plan: plan, today: input.today,
            similar: input.similar.filter { history.sharesRuns(since: $0.day, until: $0.day) },
            readiness: history.sharesReadiness(from: input.today, to: input.today) ? input.readiness : nil,
            weekDoneKm: sharesWeek ? input.weekDoneKm : 0, weekPlannedKm: sharesWeek ? input.weekPlannedKm : 0, weekGoalKm: input.weekGoalKm,
            daysSinceHard: input.daysSinceHard.flatMap { history.sharesRuns(since: day.adding(days: -$0)) ? $0 : nil },
            race: input.race.map { race in
                PlannedRaceContext(
                    name: race.name, days: race.days, longestKilometers: sharesBlock ? race.longestKilometers : .infinity, longTargetKilometers: race.longTargetKilometers
                )
            },
            course: input.course, completed: input.completed,
            easyBand: sharesPrediction ? input.easyBand : nil, goals: input.goals, zones: input.zones,
            gel: sharesPrediction && sharesFade ? input.gel : nil,
            loop: input.loop.map { BriefingLoopDay(isLong: $0.isLong, canChange: $0.canChange, time: sharesPrediction ? $0.time : nil) }
        )
    }

    static func nextRace(
        info: RaceInfo, today: Day, outlook: RaceOutlookFacts, checklist: [ChecklistItem], blockReading: String, strategy: [KmPlan], target: StrategyTarget?, block: [BlockWeek],
        taper: TaperPlan?
    ) -> ChatSharing {
        let blockStart = block.first?.start
        let prediction = FactHistory.runs(since: CalculationHistory.predictionStart(on: today))
        var facts = [
            SharedFact.make(String(format: C.raceNext, RacesText.distanceText(info.distance))), SharedFact.make(String(format: C.raceDaysFormat, max(today.days(until: info.day), 0))), goal(info),
            SharedFact.make(outlook.today.map { String(format: C.todayFormat, WorkoutFormat.clock($0)) }, prediction), SharedFact.make(outlook.sentence, prediction),
            SharedFact.make(blockReading, .runs(since: blockStart.map { min($0, recentWeeksStart(today)) })), SharedFact.make(taper?.advice, .runs(since: nil)),
        ]
        facts += checklist.filter { $0.kind != .hrv }.map { item in
            SharedFact(text: "\(item.title): \(item.detail).", history: history(item.kind, goalSeconds: info.goalSeconds, blockStart: blockStart, today: today))
        }
        facts.append(list(C.strategyPrefix, strategy.map { String(format: C.paceFormat, $0.index + 1, WorkoutFormat.clock($0.pace)) }).map {
            SharedFact(text: $0, history: target.history(today: today))
        })
        facts.append(SharedFact.make(list(C.weeksPrefix, block.map { TodayText.decimal($0.km, fractionDigits: 1) + ($0.projected ? C.projectedSuffix : "") }), .runs(since: blockStart)))
        facts.append(SharedFact.make(taper.flatMap { list(C.taperPrefix, $0.weeks.map { TodayText.decimal($0.targetKm ?? $0.doneKm, fractionDigits: 1) }) }, .runs(since: nil)))
        return .facts(clean(facts, hiding: [info.name, info.city]))
    }

    private static func recentWeeksStart(_ today: Day) -> Day {
        today.weekStart.adding(days: -RacesConstants.recentWeeks * RacesConstants.daysPerWeek)
    }

    private static func history(_ kind: ChecklistKind, goalSeconds: Double?, blockStart: Day?, today: Day) -> [FactHistory] {
        switch kind {
        case .course, .goal: []
        case .vo2max, .hrv: [.runs(since: nil)]
        case .longRun: [.runs(since: blockStart)]
        case .racePace, .tuneUp: [.runs(since: blockStart)] + (goalSeconds == nil ? [.runs(since: CalculationHistory.predictionStart(on: today))] : [])
        case .weeklyVolume: [.runs(since: recentWeeksStart(today))]
        case .raceDayForm: [.runs(since: today.adding(days: -RacesConstants.loadHistoryDays))]
        case .thresholdPace:
            [.runs(since: RacesConstants.checklistPeriod.windowStart(today: today, planStart: nil).flatMap { CalculationHistory.metricStart(.thresholdPace, from: $0) })]
        }
    }

    static func completedRace(_ summary: CompletedRaceSummary) -> ChatSharing {
        guard let activityId = summary.resultActivityId, DetailedNarrativePrivacy.canSend(activityId) else { return .none }
        let day = summary.info.day
        let run = FactHistory.runs(since: day, until: day)
        let eve = FactHistory.runs(since: CalculationHistory.predictionStart(on: day.adding(days: -1)), until: day)
        var facts = [
            SharedFact.make(String(format: C.raceDone, RacesText.distanceText(summary.info.distance))), goal(summary.info),
            SharedFact.make(summary.resultSeconds.map { String(format: C.resultFormat, WorkoutFormat.clock($0)) }, run), SharedFact.make(summary.resultVsGoalPhrase.map { $0 + "." }, run),
            SharedFact.make(summary.eveSeconds.map { String(format: C.eveFormat, WorkoutFormat.clock($0)) }, eve), SharedFact.make(summary.resultVsEvePhrase.map { $0 + "." }, eve),
            SharedFact.make(summary.isPR ? C.personalRecord : nil, .runs(since: nil, until: day)),
            SharedFact.make(list(C.splitsPrefix, summary.splits.map { String(format: C.paceFormat, $0.index + 1, WorkoutFormat.clock($0.pace)) }), run),
            SharedFact.make(list(C.plannedSplitsPrefix, summary.splits.compactMap { split in split.planned.map { String(format: C.paceFormat, split.index + 1, WorkoutFormat.clock($0)) } }), eve),
        ]
        facts += (summary.lesson.negative + summary.lesson.positive + summary.lesson.expected).map { item in
            SharedFact.make(item.text + (item.evidence.map { " (\($0))" } ?? "") + ". " + item.why, eve)
        }
        return .facts(clean(facts, hiding: [summary.info.name, summary.info.city]))
    }

    static func trainer(_ plan: TrainerPlan, facts: [String], history: TrainerHistory, today: Day, upcoming: [TrainerWorkout]) -> ChatSharing {
        let target = [
            plan.target.distanceMeters.map(TrainerText.distance), plan.target.goalSeconds.map { WorkoutFormat.clock($0) },
        ].compactMap { $0 }.joined(separator: C.itemSeparator)
        let prediction = FactHistory.runs(since: CalculationHistory.predictionStart(on: min(plan.weeks.map(\.start).min() ?? today, today)))
        let days = upcoming.flatMap { workout -> [SharedFact?] in
            let when = switch today.days(until: workout.day) {
            case 0: C.relativeToday
            case 1: C.relativeTomorrow
            case let days: String(format: C.relativeFormat, days)
            }
            let line = SharedFact.make(String(format: C.upcomingFormat, TrainerText.weekdayShort(workout.day), when, describe(workout)))
            guard workout.kind != .off else { return [line] }
            let readiness = workout.rationale.localizedStandardContains(C.readinessWord) ? [FactHistory.readiness(today)] : []
            let reason = String(format: C.reasonFormat, TrainerText.weekdayShort(workout.day), workout.rationale)
            return [line, SharedFact(text: reason, history: [prediction] + readiness)]
        }
        let runs = history.runs.filter { $0.day <= today && $0.meters > 0 }.sorted { $0.day > $1.day }.prefix(TrainerChatConstants.recentRuns).map { run in
            SharedFact.make(String(format: C.recentFormat, run.day.days(until: today), [
                TrainerText.distance(run.meters), TrainerChatConstants.runKindName(run.kind), TrainerText.pace(run.seconds / (run.meters / WorkoutConstants.metersPerKilometer)),
            ].joined(separator: C.itemSeparator)) + ".", .runs(since: run.day, until: run.day))
        }
        let paces = SharedFact.make(TrainerChatContextBuilder.pacesLine(plan.paces), prediction)
        let header = [SharedFact.make(C.trainer), SharedFact.make(target.isEmpty ? nil : String(format: C.targetFormat, target) + "."), paces] + facts.map { SharedFact.make($0) }
        return .facts(clean(header + days + runs, hiding: [plan.target.name]))
    }

    static func describe(_ workout: TrainerWorkout) -> String {
        guard workout.kind != .off else { return TrainerText.restTitle + "." }
        let steps = TrainerText.stepRows(workout).map { $0.detail.isEmpty ? $0.title : "\($0.title) \($0.detail)" }
        return ([TrainerText.kindName(workout.kind), TrainerText.distance(workout.totalMeters), TrainerText.paceRange(low: workout.paceLow, high: workout.paceHigh)].compactMap { $0 } + steps)
            .joined(separator: C.itemSeparator) + "."
    }

    static func evolution(facts: [SharedFact?], records: [PersonalRecord], goals: [GoalSnapshot], today: Day) -> ChatSharing {
        let records = records.map { record in
            let day = Day.today(now: record.date)
            return SharedFact.make(String(format: C.recordFormat, record.label, WorkoutFormat.clock(record.seconds), day.days(until: today)), .runs(since: nil))
        }
        return .facts(clean([SharedFact.make(C.evolution)] + facts + records + self.goals(goals).map { SharedFact.make($0) }, hiding: []))
    }

    private static func goal(_ info: RaceInfo) -> SharedFact? {
        SharedFact.make(info.goalSeconds.map { String(format: C.goalFormat, WorkoutFormat.clock($0), RacesText.goalPaceText(goalSeconds: $0, distance: info.distance)) })
    }

    private static func list(_ prefix: String, _ items: [String]) -> String? {
        items.isEmpty ? nil : prefix + items.joined(separator: C.itemSeparator) + "."
    }
}
