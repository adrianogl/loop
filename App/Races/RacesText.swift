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
        "\(WorkoutFormat.clock(secondsPerKm)) \(WorkoutConstants.paceUnit)"
    }

    static func goalPaceText(goalSeconds: Double, distance: Double) -> String {
        paceText(goalSeconds / (distance / C.metersPerKm))
    }

    static func distanceText(_ meters: Double) -> String {
        if let option = C.distanceMeters.first(where: { abs($0.value - meters) < C.distanceTolerance })?.key,
           let title = C.distanceTitles[option] {
            return title
        }
        return WorkoutListModel.distanceText(meters)
    }

    static func dateText(_ day: Day) -> String {
        "\(day.day) de \(TodayConstants.months[day.month - 1]) de \(day.year)"
    }

    static func shortDate(_ day: Day) -> String {
        String(format: C.shortDateFormat, day.day, day.month)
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
        let seconds = abs(delta)
        let amount = seconds < C.secondsPerMinute ? "\(Int(seconds)) s" : WorkoutFormat.clock(seconds)
        return String(format: delta > 0 ? C.aboveFormat : C.belowFormat, amount, target)
    }

    static func assessmentSentence(goalSeconds: Double, referenceSeconds: Double, reference: AssessmentReference) -> String? {
        guard let level = assessGoal(goalSeconds: goalSeconds, predictionSeconds: referenceSeconds),
              let word = C.assessmentWords[level]
        else { return nil }
        let gap = (referenceSeconds - goalSeconds) / referenceSeconds * 100
        let side = gap >= 0 ? C.below : C.above
        let target = reference == .raceDayProjection ? C.referenceRaceDay : C.referenceToday
        return String(format: C.assessmentFormat, word, TodayText.decimal(abs(gap), fractionDigits: 1), side, target)
    }

    static func blockReading(block: [BlockWeek], today: Day, longestRun: Double?, longRunTarget: Double) -> String {
        let currentWeek = today.weekStart
        let recent = (1...C.recentWeeks).map { offset in
            block.first { $0.start == currentWeek.adding(days: -C.daysPerWeek * offset) }?.km
        }
        let known = recent.compactMap { $0 }
        let average = known.isEmpty ? 0 : known.reduce(0, +) / Double(known.count)
        guard let first = block.first, first.start <= currentWeek else {
            let weeks = block.first.map { currentWeek.days(until: $0.start) / C.daysPerWeek } ?? 0
            return String(format: C.blockReadingBeforeFormat, weeks, km(average))
        }
        let week = first.start.days(until: currentWeek) / C.daysPerWeek + 1
        let biggest = block.filter { !$0.projected }.map(\.km).max() ?? 0
        return String(
            format: C.blockReadingFormat,
            min(week, block.count), block.count, km(average), km(biggest),
            km((longestRun ?? 0) / C.metersPerKm), km(longRunTarget / C.metersPerKm)
        )
    }

    static func km(_ value: Double) -> String {
        TodayText.decimal(value, fractionDigits: value.rounded() == value || value >= 100 ? 0 : 1)
    }

    static func grade(_ value: Double) -> String {
        TodayText.signed(value * 100, fractionDigits: 1) + "%"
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
        [String(format: C.priorityFormat, info.priority.rawValue), dateText, distanceText(info.distance), info.city, info.startTime.map { String(format: C.startFormat, $0) }]
            .compactMap { $0 }.joined(separator: C.captionSeparator)
    }

    static func goalLine(goal: Double?, days: Int) -> String {
        [goal.map { C.arrow + WorkoutFormat.clock($0) }, countdownText(days: days)].compactMap { $0 }.joined(separator: " ")
    }

    static func nextHeadline(target: RaceTargetData, summary: GoalSummary?, hasGoal: Bool) -> (primary: String, secondary: String?) {
        guard hasGoal else {
            return (C.noGoalShort, target.predictionSeconds.map { String(format: C.todayPredictionFormat, WorkoutFormat.clock($0)) })
        }
        guard let gap = target.gapText else { return (C.noPredictionForGoal, nil) }
        return (gap.prefix(1).uppercased() + gap.dropFirst() + ".", summary?.sentence)
    }

    static func checklistTitle(_ items: [ChecklistItem]) -> String {
        C.readySection + C.captionSeparator + String(format: C.checklistCountFormat, items.filter { $0.status == .ok }.count, items.count)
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
