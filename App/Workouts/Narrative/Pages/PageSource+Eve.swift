import Foundation
import Insights
import LoopCore
import Metrics
import WorkoutAnalysis

struct EvePageInput: Equatable, Sendable {
    let info: RaceInfo
    let strategy: [KmPlan]
    let hasCourse: Bool
    let prediction: Double?
    let weeks: [BlockWeek]
    var target: StrategyTarget?
    let today: Day
}

extension PageSource {
    private typealias C = EvePageConstants

    static func isEve(_ info: RaceInfo, today: Day, minutes: Int) -> Bool {
        switch today.days(until: info.day) {
        case 1: true
        case 0: startMinutes(info.startTime).map { minutes < $0 } ?? true
        default: false
        }
    }

    static func eveDay(_ info: RaceInfo, at date: Date, timeZone: TimeZone = .current) -> Day? {
        let clock = Calendar.current.dateComponents(in: timeZone, from: date)
        let day = Day.today(in: timeZone, now: date)
        return isEve(info, today: day, minutes: (clock.hour ?? 0) * C.minutesPerHour + (clock.minute ?? 0)) ? day : nil
    }

    static func eve(_ input: EvePageInput, history: SharedHistory?) -> PageSource? {
        let segments = raceSegments(input.strategy, distance: input.info.distance)
        guard let start = segments.first, let finish = segments.last, segments.count > 1 else { return nil }
        let climb = input.hasCourse ? hardest(input.strategy) : nil
        let week = arrival(input)
        var source = PageSource(kind: .eve, key: input.info.id.uuidString, version: version(input), canSend: history?.shares(strategy(input, "")) ?? false)
        source.topics = [
            SummaryTopic(mark: .standout, title: C.fastStart, detail: line(start, plural: C.startFormat, single: C.singleStartFormat)),
            climb.map {
                SummaryTopic(
                    mark: .attention, title: String(format: C.climbTitleFormat, $0.index + 1),
                    detail: String(format: C.climbFormat, grade($0), RacesText.paceText($0.pace))
                )
            } ?? SummaryTopic(mark: .standout, title: C.finishTitle, detail: line(finish, plural: C.finishFormat, single: C.singleFinishFormat)),
            week,
        ].compactMap { $0 }
        source.facts = history?.shared(facts(input, segments: segments, climb: climb)) ?? []
        return source
    }

    private static func startMinutes(_ text: String?) -> Int? {
        guard let parts = text?.split(separator: ":").compactMap({ Int($0) }), parts.count == 2 else { return nil }
        return parts[0] * C.minutesPerHour + parts[1]
    }

    private static func hardest(_ strategy: [KmPlan]) -> KmPlan? {
        strategy.max { $0.grade < $1.grade }.flatMap { $0.grade * 100 >= C.minimumGrade ? $0 : nil }
    }

    private static func grade(_ plan: KmPlan) -> String { TodayText.decimal(plan.grade * 100, fractionDigits: 1) }

    private static func line(_ segment: RaceSegment, plural: String, single: String) -> String {
        let pace = RacesText.paceText(segment.pace)
        return segment.plans.count == 1 ? String(format: single, pace) : String(format: plural, segment.plans.count, pace)
    }

    private static func done(_ input: EvePageInput) -> (week: Double, biggest: Double)? {
        let done = input.weeks.filter { !$0.projected || $0.start == input.today.weekStart }
        guard let week = done.last(where: { $0.start == input.today.weekStart }), let biggest = done.dropLast().map(\.km).max(), biggest > 0 else { return nil }
        return (week.km, biggest)
    }

    private static func arrival(_ input: EvePageInput) -> SummaryTopic? {
        let times = input.prediction.map { prediction in
            input.info.goalSeconds.map { String(format: C.predictionGoalFormat, WorkoutFormat.clock(prediction), WorkoutFormat.clock($0)) }
                ?? String(format: C.predictionFormat, WorkoutFormat.clock(prediction))
        }
        if let done = done(input) {
            let isLighter = done.week < done.biggest
            let detail = [String(format: C.weekFormat, kilometers(done.week), kilometers(done.biggest)), times].compactMap { $0 }.joined(separator: " ")
            return SummaryTopic(mark: isLighter ? .good : .attention, title: isLighter ? C.lighterTitle : C.heavierTitle, detail: detail)
        }
        guard let times, let prediction = input.prediction else { return nil }
        guard input.info.goalSeconds != nil else { return SummaryTopic(mark: .good, title: C.arrivalTitle, detail: times) }
        let isFar = input.info.goalSeconds.map { prediction > $0 } ?? false
        return SummaryTopic(mark: isFar ? .attention : .good, title: isFar ? C.farTitle : C.readyTitle, detail: times)
    }

    private static func version(_ input: EvePageInput) -> String {
        let goal = input.info.goalSeconds.map { String(Int($0.rounded())) } ?? ""
        let strategy = input.strategy.map { "\(Int($0.pace.rounded())):\(Int(($0.grade * 1_000).rounded()))" }
        return ([goal, String(Int(input.info.distance)), input.hasCourse ? "1" : "0"] + strategy).joined(separator: "|")
    }

    private static func facts(_ input: EvePageInput, segments: [RaceSegment], climb: KmPlan?) -> [SharedFact] {
        var facts = [
            SharedFact.make(String(format: C.raceFormat, RacesText.distanceText(input.info.distance))),
            .make(input.info.goalSeconds.map { String(format: C.goalFormat, WorkoutFormat.clock($0), RacesText.goalPaceText(goalSeconds: $0, distance: input.info.distance)) }),
            .make(input.prediction.map { String(format: C.predictionFormat, WorkoutFormat.clock($0)) }, .runs(since: CalculationHistory.predictionStart(on: input.today))),
        ]
        var plan: [String?] = segments.map { segment in
            String(
                format: C.segmentFormat, C.phases[segment.phase] ?? "", (segment.plans.first?.index ?? 0) + 1, (segment.plans.last?.index ?? 0) + 1,
                RacesText.paceText(segment.pace)
            )
        }
        plan.append(segments.first.map { line($0, plural: C.startFormat, single: C.singleStartFormat) })
        plan += input.strategy.map { kilometer in
            let isClimb = input.hasCourse && kilometer.grade * 100 >= C.minimumGrade
            return String(format: C.paceFormat, kilometer.index + 1, RacesText.paceText(kilometer.pace)) + (isClimb ? ", " + String(format: C.gradeFormat, grade(kilometer)) : "") + "."
        }
        plan.append(climb.map { String(format: C.hardestFormat, $0.index + 1) })
        facts += plan.compactMap { $0 }.map { strategy(input, $0) }
        if let done = done(input) {
            let weeks = FactHistory.runs(since: input.weeks.first?.start)
            facts += [.make(String(format: C.thisWeekFormat, kilometers(done.week)), weeks), .make(String(format: C.biggestFormat, kilometers(done.biggest)), weeks)]
        }
        return facts.compactMap { $0 }
    }

    private static func strategy(_ input: EvePageInput, _ text: String) -> SharedFact {
        SharedFact(text: text, history: input.target.history(today: input.today))
    }

    private static func kilometers(_ value: Double) -> String { TodayText.decimal(value.rounded(), fractionDigits: 0) }
}
