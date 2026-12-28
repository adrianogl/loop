import Foundation
import Insights
import Storage
import LoopCore
import WorkoutAnalysis

enum LastRunBuilder {
    private typealias C = LastRunConstants

    static func kind(of record: ActivityRecord) -> SessionKind {
        SessionKind(run: classifyRun(record, longGoalKm: nil, raceGoalKms: []))
    }

    static func similar(to record: ActivityRecord, among records: [ActivityRecord]) -> [ActivityRecord] {
        let kind = kind(of: record)
        let earliest = record.start.addingTimeInterval(-C.windowDays * C.secondsPerDay)
        return records
            .filter {
                ActivityTypeKey.isRun($0.typeKey) && $0.activityId != record.activityId
                    && $0.start < record.start && $0.start >= earliest && Self.kind(of: $0) == kind && $0.comparisonName == record.comparisonName && isHeartRateComparable($0, record)
            }
            .sorted { $0.start > $1.start }
            .prefix(C.maxSimilar)
            .map { $0 }
    }

    static func sameBase(_ first: ActivityRecord, _ second: ActivityRecord) -> Bool {
        (blockWork(first) != nil) == (blockWork(second) != nil)
    }

    static func paceSeconds(_ record: ActivityRecord) -> Double? {
        if let work = blockWork(record) { return work.paceSeconds }
        guard let meters = record.distance, meters > 0, let seconds = record.movingDuration ?? record.duration else { return nil }
        return seconds / (meters / WorkoutConstants.metersPerKilometer)
    }

    static func heartRate(_ record: ActivityRecord) -> Double? {
        blockWork(record)?.heartRate ?? record.averageHR
    }

    static func blocksOnTarget(_ record: ActivityRecord) -> BlockTarget? {
        guard let work = blockWork(record) else { return nil }
        return blockTarget(WorkoutAnalysisStore.stored(record)?.blocks ?? work.blocks)
    }

    static func shortDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = WorkoutConstants.locale
        formatter.dateFormat = C.shortDateFormat
        return formatter.string(from: date)
    }

    static func isHeartRateHigh(current: Double?, similar: [Double]) -> Bool {
        guard let current, !similar.isEmpty else { return false }
        return current >= similar.reduce(0, +) / Double(similar.count) + C.heartRateHighDelta
    }

    static func chart(_ splits: [LastRunSplit]) -> LastRunChartData {
        func normalize(_ values: [(Int, Double)], inverted: Bool) -> [LastRunChartPoint] {
            guard let low = values.map(\.1).min(), let high = values.map(\.1).max() else { return [] }
            let span = high - low
            return values.map { km, value in
                let share = span > 0 ? (value - low) / span : 0.5
                return LastRunChartPoint(km: km, value: inverted ? 1 - share : share)
            }
        }
        return LastRunChartData(
            pace: normalize(splits.map { ($0.km, $0.paceSeconds) }, inverted: true),
            heartRate: normalize(splits.compactMap { split in split.heartRate.map { (split.km, $0) } }, inverted: false)
        )
    }

    static func duration(seconds: Double?) -> String? {
        guard let seconds, seconds > 0 else { return nil }
        let minutes = Int((seconds / C.secondsPerMinute).rounded())
        guard minutes >= C.minutesPerHour else { return String(format: C.minutesFormat, minutes) }
        return String(format: C.hoursMinutesFormat, minutes / C.minutesPerHour, minutes % C.minutesPerHour)
    }

    static func dateText(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = WorkoutConstants.locale
        formatter.dateFormat = C.dateFormat
        return formatter.string(from: date).replacingOccurrences(of: ".", with: "")
    }

    static func reading(
        kind: SessionKind,
        paceSeconds: Double?,
        averageHeartRate: Int?,
        fadeKm: Int?,
        readiness: Int?,
        reference: LastRunReference?,
        referenceName: TrainerWorkoutName? = nil
    ) -> String? {
        guard referenceName?.hasPaceTarget != false, let reference, let paceSeconds, let referencePace = reference.paceSeconds else { return nil }
        let name = referenceName?.inline ?? C.kindNames[kind] ?? ""
        let feminine = C.feminineKinds.contains(kind)
        let article = referenceName?.article ?? (feminine ? C.articles.feminine : C.articles.masculine)
        let contraction = referenceName?.ofArticle ?? (feminine ? C.contractions.feminine : C.contractions.masculine)
        let delta = Int((paceSeconds - referencePace).rounded())
        var text: String
        if abs(Double(delta)) <= C.paceSameSeconds {
            text = String(format: C.samePaceFormat, contraction, name, reference.dateText)
        } else if delta < 0 {
            text = String(format: C.fasterFormat, -delta, article, name, reference.dateText)
        } else {
            text = String(format: C.slowerFormat, delta, article, name, reference.dateText)
        }
        if let heartRate = averageHeartRate, let referenceHeartRate = reference.averageHeartRate {
            let difference = heartRate - referenceHeartRate
            if Double(difference) >= C.heartRateSameDelta {
                text += String(format: C.heartRateHigher, difference)
            } else if Double(-difference) >= C.heartRateSameDelta {
                text += String(format: C.heartRateLower, -difference)
            } else {
                text += C.heartRateSame
            }
        }
        if let fadeKm { text += String(format: C.fadeReading, fadeKm) }
        text += "."
        if let readiness, readiness < C.readinessLow { text += String(format: C.readinessFormat, readiness) }
        return text
    }

    static func relativeDay(_ run: LastRunSummary, today: Day) -> String {
        switch run.day.map({ $0.days(until: today) }) {
        case 0: C.relativeToday
        case 1: C.relativeYesterday
        default: run.dateText
        }
    }

    static func kindTitle(_ run: LastRunSummary) -> String? {
        TrainerWorkoutName(title: run.title)?.dayTitle ?? run.kind.flatMap { C.kindTitles[$0] }
    }

    private static func isNamedApart(_ run: LastRunSummary) -> Bool {
        guard let name = TrainerWorkoutName(title: run.title)?.dayTitle else { return false }
        return name != run.kind.flatMap { C.kindTitles[$0] }
    }

    static func recentTitle(_ run: LastRunSummary) -> String? {
        isNamedApart(run) ? C.similarTitle : run.kind.flatMap { C.recentTitles[$0] }
    }

    static func noSimilar(_ run: LastRunSummary) -> String {
        isNamedApart(run) ? C.noSimilarNamed : String(format: C.noSimilarFormat, run.kind.flatMap { C.kindNames[$0] } ?? "")
    }

    static func compactTitle(_ run: LastRunSummary) -> String {
        let name = kindTitle(run) ?? run.title
        guard let km = run.kilometers else { return name }
        return String(format: C.compactTitleFormat, name, TodayText.decimal(km, fractionDigits: 1))
    }

    static func compactLine(_ run: LastRunSummary, plannedKm: Double?) -> String {
        var parts: [String] = []
        if let pace = run.paceSeconds { parts.append(WorkoutFormat.clock(pace) + WorkoutConstants.paceUnit) }
        if let heartRate = run.averageHeartRate { parts.append(String(format: C.compactHeartRateFormat, heartRate)) }
        if let fade = run.fadeKm { parts.append(String(format: C.fadeFormat, fade)) }
        if let plannedKm, plannedKm > 0, let km = run.kilometers {
            parts.append(String(format: C.compactPlanFormat, Int((km / plannedKm * 100).rounded())))
        }
        return parts.joined(separator: " · ")
    }
}
