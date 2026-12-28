import Insights
import Foundation
import Metrics
import LoopCore
import WorkoutAnalysis

enum RacesText {
    typealias C = RacesConstants

    static func signedClock(_ value: Double?, minus reference: Double?) -> String? {
        guard let value, let reference else { return nil }
        let delta = value - reference
        let magnitude = WorkoutFormat.clock(abs(delta))
        if Int(abs(delta).rounded()) == 0 { return magnitude }
        return (delta > 0 ? "+" : TodayConstants.minusSign) + magnitude
    }

    static func paceText(_ secondsPerKm: Double) -> String {
        "\(WorkoutFormat.clock(secondsPerKm))\(WorkoutConstants.paceUnit)"
    }

    static func tightPace(_ secondsPerKm: Double) -> String {
        WorkoutFormat.clock(secondsPerKm) + WorkoutConstants.paceUnit
    }

    static func goalPaceText(goalSeconds: Double, distance: Double) -> String {
        paceText(goalSeconds / (distance / C.metersPerKm))
    }

    static func distanceText(_ meters: Double) -> String {
        if let option = C.distanceMeters.first(where: { abs($0.value - meters) < C.distanceTolerance })?.key,
           let title = C.distanceTitles[option] {
            return title
        }
        return "\(km((meters / C.metersPerKm * 10).rounded() / 10)) \(WorkoutConstants.distanceUnit)"
    }

    static func dateText(_ day: Day) -> String {
        "\(day.day) de \(TodayConstants.months[day.month - 1]) de \(day.year)"
    }

    static func shortDate(_ day: Day) -> String {
        String(format: C.shortDateFormat, day.day, day.month)
    }

    static func dayText(_ day: Day, today: Day) -> String {
        guard day < today.adding(days: C.daysPerYear) else { return dateText(day) }
        return "\(day.day) de \(TodayConstants.months[day.month - 1])"
    }

    static func completedDate(_ day: Day, today: Day) -> String {
        let text = "\(day.day) de \(TodayConstants.months[day.month - 1].prefix(C.shortMonthLength))"
        return day.year == today.year ? text : "\(text) de \(day.year)"
    }

    static func countdownText(days: Int) -> String {
        switch days {
        case 0: C.raceToday
        case 1: C.inOneDay
        default: String(format: C.inDaysFormat, days)
        }
    }

    static func goalGapText(prediction: Double?, goal: Double?) -> String? {
        gapPhrase(prediction, minus: goal, target: C.goalTarget, equal: C.onGoal)
    }

    static func gapPhrase(_ value: Double?, minus reference: Double?, target: String, equal: String) -> String? {
        guard let value, let reference else { return nil }
        let delta = (value - reference).rounded()
        guard delta != 0 else { return equal }
        return String(format: delta > 0 ? C.aboveFormat : C.belowFormat, amount(abs(delta)), target)
    }

    static func remainingText(prediction: Double?, goal: Double?) -> String? {
        guard let prediction, let goal else { return nil }
        let delta = (prediction - goal).rounded()
        return delta > 0 ? remaining(delta) : goalGapText(prediction: prediction, goal: goal)
    }

    static func remaining(_ seconds: Double) -> String {
        String(format: C.remainingFormat, amount(seconds))
    }

    private static func amount(_ seconds: Double) -> String {
        let rounded = seconds.rounded()
        return rounded < C.secondsPerMinute ? "\(Int(rounded)) s" : WorkoutFormat.clock(rounded)
    }

    static func goalTitle(_ goal: Double?) -> String {
        goal.map { String(format: C.goalFormat, WorkoutFormat.clock($0)) } ?? C.withoutGoal
    }

    static func todayText(_ prediction: Double?) -> String {
        prediction.map { String(format: C.todayFormat, WorkoutFormat.clock($0)) } ?? C.noPrediction
    }

    static func timelineCaption(_ target: RaceTargetData, weather: RaceWeatherReading?) -> String {
        [target.distanceText, RaceCountdownText.list(weeks: target.weeks, days: target.days, weather: weather.map(RaceWeatherText.short))]
            .joined(separator: C.captionSeparator)
    }

    static func daysText(_ days: Int) -> String {
        switch days {
        case 0: C.raceToday
        case 1: C.inOneDay
        default: String(format: C.daysFormat, days)
        }
    }

    static func completedCount(_ count: Int) -> String {
        count == 1 ? C.completedOne : String(format: C.completedFormat, count)
    }

    static func assessmentSentence(goalSeconds: Double, predictionSeconds: Double) -> String? {
        guard let level = assessGoal(goalSeconds: goalSeconds, predictionSeconds: predictionSeconds),
              let word = C.assessmentWords[level]
        else { return nil }
        let gap = (predictionSeconds - goalSeconds) / predictionSeconds * 100
        let side = gap >= 0 ? C.below : C.above
        return String(format: C.assessmentFormat, word, TodayText.decimal(abs(gap), fractionDigits: 1), side, C.referenceToday)
    }

    static func blockReading(block: [BlockWeek], today: Day, recentAverage: Double?, longestRun: Double?, longRunTarget: Double) -> String {
        let currentWeek = today.weekStart
        guard let first = block.first, first.start <= currentWeek else {
            let weeks = block.first.map { currentWeek.days(until: $0.start) / C.daysPerWeek } ?? 0
            let start = weeks == 1 ? C.blockReadingNextWeek : String(format: C.blockReadingBeforeFormat, weeks)
            return start + (recentAverage.map { String(format: C.blockReadingArrivalFormat, TodayText.decimal($0, fractionDigits: 0)) } ?? "")
        }
        let week = first.start.days(until: currentWeek) / C.daysPerWeek + 1
        let biggest = block.filter { !$0.projected }.map(\.km).max() ?? 0
        return String(
            format: C.blockReadingFormat,
            min(week, block.count), block.count, km(recentAverage ?? 0), km(biggest),
            km((longestRun ?? 0) / C.metersPerKm), km(longRunTarget / C.metersPerKm)
        )
    }

    static func km(_ value: Double) -> String {
        TodayText.decimal(value, fractionDigits: value.rounded() == value || value >= 100 ? 0 : 1)
    }

    static func grade(_ value: Double) -> String {
        let percent = (value * 1_000).rounded() / 10
        return (percent == 0 ? TodayText.decimal(0, fractionDigits: 1) : TodayText.signed(percent, fractionDigits: 1)) + "%"
    }

    static func candidateDetail(_ candidate: RaceCandidate) -> String {
        var parts = [dateText(candidate.day), WorkoutListModel.distanceText(candidate.distance), WorkoutListModel.clockText(candidate.seconds)]
        if let heartRate = candidate.averageHeartRate {
            parts.append("\(heartRate) \(RacesConstants.candidateHeartRateUnit)")
        }
        return parts.joined(separator: RacesConstants.captionSeparator)
    }

    static func listHeadline(target: RaceTargetData?, completed: Int, pending: Int = 0) -> (primary: String, secondary: String?) {
        if let target {
            let gap = target.gapText.map { String(format: C.predictionGapFormat, $0) }
            return (String(format: C.headlineInFormat, target.name, countdownText(days: target.days)), gap)
        }
        let completedText = completed == 1 ? C.headlineCompletedOne : String(format: C.headlineCompletedFormat, completed)
        if pending > 0 {
            return (pending == 1 ? C.headlinePendingOne : String(format: C.headlinePendingFormat, pending), completed > 0 ? completedText : nil)
        }
        if completed > 0 {
            return (completedText, nil)
        }
        return (C.emptyTitle + ".", C.emptyList)
    }

    static func nextCaption(_ info: RaceInfo, dateText: String) -> String {
        let when = [dateText, info.startTime.map(startText)].compactMap { $0 }.joined(separator: C.listSeparator)
        return [String(format: C.priorityFormat, info.priority.rawValue), when, distanceText(info.distance), info.city]
            .compactMap { $0 }.joined(separator: C.captionSeparator)
    }

    static func startText(_ time: String) -> String {
        let parts = time.split(separator: ":").compactMap { Int($0) }
        guard let hour = parts.first else { return time }
        let minutes = parts.dropFirst().first ?? 0
        return minutes == 0 ? "\(hour)h" : String(format: "%dh%02d", hour, minutes)
    }

    static func todayAssessment(prediction: Double?, goal: Double?) -> String {
        let word = prediction.flatMap { today in goal.flatMap { assessGoal(goalSeconds: $0, predictionSeconds: today) } }.flatMap { C.assessmentWords[$0] }
        return [todayText(prediction), word.map { String(format: C.assessmentShortFormat, $0) }].compactMap { $0 }.joined(separator: C.captionSeparator)
    }

    static func targetLabel(_ target: StrategyTarget) -> String {
        let text = String(format: C.targetFormat, WorkoutFormat.clock(target.seconds))
        switch target.source {
        case .todayPrediction: return text
        case .goal: return text + C.targetGoalSuffix
        case .frozen: return text + (target.frozenOn.map { String(format: C.targetFrozenFormat, $0.day, $0.month) } ?? "")
        }
    }

    static func checklistSpoken(done: Int, open: Int, waiting: Int) -> String {
        [
            String(format: C.checklistSpokenDoneFormat, done),
            open > 0 ? String(format: C.checklistSpokenOpenFormat, open) : nil,
            waiting > 0 ? String(format: C.checklistSpokenWaitingFormat, waiting) : nil,
        ].compactMap { $0 }.joined(separator: C.listSeparator)
    }

    static func waitingTitle(_ count: Int, start: String) -> String {
        count == 1 ? String(format: C.waitingOneFormat, start) : String(format: C.waitingFormat, count, start)
    }

    static func waitingDetail(_ items: [ChecklistItem]) -> String {
        list(items.map { $0.title.prefix(1).lowercased() + $0.title.dropFirst() })
    }

    static func list(_ items: [String]) -> String {
        guard let last = items.last, items.count > 1 else { return items.first ?? "" }
        return items.dropLast().joined(separator: C.listSeparator) + C.listAnd + last
    }

    static func kmList(_ values: [Double]) -> String {
        String(format: C.kmFormat, list(values.map(km)))
    }

    static func climb(_ climb: CourseClimb) -> String {
        String(format: CoursePointsConstants.climbFormat, km(rounded(climb.startKm)), km(rounded(climb.endKm)), Int(climb.gain.rounded()))
    }

    private static func rounded(_ value: Double) -> Double {
        (value * 10).rounded() / 10
    }

    static func kmRange(_ segment: RaceSegment) -> String {
        let first = (segment.plans.first?.index ?? 0) + 1
        let last = (segment.plans.last?.index ?? 0) + 1
        return first == last ? String(format: C.kmFormat, "\(first)") : String(format: C.kmRangeFormat, first, last)
    }

    static func segmentsSpoken(_ segments: [RaceSegment]) -> String {
        segments.map { String(format: C.segmentSpokenFormat, C.phaseTitles[$0.phase] ?? "", kmRange($0), WorkoutFormat.clock($0.pace)) }.joined(separator: C.captionSeparator)
    }

    static func kmSpoken(_ plan: KmPlan, elapsed: Double) -> String {
        String(format: C.kmSpokenFormat, plan.index + 1, grade(plan.grade), WorkoutFormat.clock(plan.pace), WorkoutFormat.clock(elapsed)) + (plan.manual ? C.manualSpoken : "")
    }

    static func weeksSpoken(_ weeks: [BlockWeek], today: Day) -> String {
        let done = weeks.filter { $0.start < today.weekStart }.map(\.km)
        let projection = weeks.first(where: \.projected)?.km
        let past = done.isEmpty ? RaceBlockConstants.title : String(
            format: RaceBlockConstants.spokenDoneFormat, done.count, km((done.min() ?? 0).rounded()), km((done.max() ?? 0).rounded())
        )
        return past + (projection.map { String(format: RaceBlockConstants.spokenProjectedFormat, km($0.rounded())) } ?? "")
    }

    static func paceEditorCaption(_ plan: KmPlan) -> String {
        String(format: C.paceEditorCaptionFormat, plan.index + 1, [plan.label, grade(plan.grade)].joined(separator: " "), WorkoutFormat.clock(plan.pace))
    }

    static func completedCaption(_ info: RaceInfo) -> String {
        [String(format: C.priorityFormat, info.priority.rawValue), dateText(info.day), distanceText(info.distance)].joined(separator: C.captionSeparator)
    }

    static func completedHeadline(_ summary: CompletedRaceSummary) -> (primary: String, secondary: String?) {
        guard summary.resultSeconds != nil else { return (C.noResultSentence, C.noActivity) }
        let parts = [summary.resultVsGoalPhrase, summary.resultVsEvePhrase ?? summary.eveNote].compactMap { $0 }
        let secondary = parts.isEmpty ? nil : parts.joined(separator: C.captionSeparator).prefix(1).uppercased() + parts.joined(separator: C.captionSeparator).dropFirst() + "."
        if summary.isPR { return (String(format: C.recordSentenceFormat, distanceText(summary.info.distance)), secondary) }
        return (secondary ?? C.resultDone, nil)
    }
}
