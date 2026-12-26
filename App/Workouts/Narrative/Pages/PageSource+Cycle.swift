import Foundation
import Insights
import WorkoutAnalysis

struct CyclePageSharing: Equatable, Sendable {
    var runs = false
    var predictions = false
    var readiness = false
}

extension PageSource {
    private typealias C = CyclePageConstants
    private typealias T = TrainerCycleText

    static func cycle(_ review: TrainerCycleReview, sharing: CyclePageSharing) -> PageSource {
        var source = PageSource(
            kind: .cycle, key: review.first.iso + "." + review.last.iso, version: version(review), canSend: sharing.runs && !review.weeks.isEmpty
        )
        let progress = progress(review, sharing: CyclePageSharing(runs: true, predictions: true, readiness: true))
        let sharedProgress = Self.progress(review, sharing: sharing)
        let execution = execution(review)
        source.parts = [
            progress.isEmpty ? nil : PagePart(key: C.progress, guide: sharedProgress.isEmpty ? "" : C.guides[C.progress] ?? "", draft: progress.joined(separator: " ")),
            execution.isEmpty ? nil : PagePart(key: C.execution, guide: C.guides[C.execution] ?? "", draft: execution.prefix(3).joined(separator: " ")),
        ].compactMap { $0 }
        source.facts = [String(format: C.weeksFormat, review.weeks.count)] + sharedProgress + execution + review.weeks.map {
            String(format: C.weekFormat, $0.index, TrainerText.kilometersNumber($0.doneMeters), TrainerText.kilometersNumber($0.plannedMeters)) + "."
        }
        return source
    }

    private static func version(_ review: TrainerCycleReview) -> String {
        let times = [review.raceSeconds, review.goalSeconds] + review.predictions.map(\.last)
        return ([T.volumeDone(review)] + times.map { $0.map { String(Int($0.rounded())) } ?? "" }).joined(separator: "|")
    }

    private static func progress(_ review: TrainerCycleReview, sharing: CyclePageSharing) -> [String] {
        var lines: [String?] = [review.raceSeconds.map { String(format: C.raceFormat, WorkoutFormat.clock($0)) }]
        if let race = review.raceSeconds, let goal = review.goalSeconds {
            lines.append(String(format: C.goalFormat, WorkoutFormat.clock(goal)))
            lines.append(T.raceDifference(seconds: race, goal: goal).capitalizedFirst + ".")
        }
        if sharing.predictions {
            lines += review.predictions.map { String(format: C.predictionFormat, T.predictionTitle($0.meters), WorkoutFormat.clock($0.first), WorkoutFormat.clock($0.last)) }
        }
        if sharing.readiness, let first = review.readinessFirst, let last = review.readinessLast {
            lines.append(String(format: C.readinessFormat, Int(first.rounded()), Int(last.rounded())))
            lines.append(String(format: C.lowReadinessFormat, review.lowReadinessDays))
        }
        return lines.compactMap { $0 }
    }

    private static func execution(_ review: TrainerCycleReview) -> [String] {
        guard !review.weeks.isEmpty else { return [] }
        let counts = [(T.keyLong, review.long), (T.keyThreshold, review.threshold), (T.keyVo2, review.vo2), (T.keyMediumLong, review.mediumLong)]
        let peak = review.weeks.map(\.doneMeters).max() ?? 0
        return [
            String(format: C.volumeFormat, T.volumeDone(review), T.volumeShare(review)),
            String(format: C.peakFormat, TrainerText.kilometersNumber(peak)),
        ] + counts.filter { $0.1.total > 0 }.map { String(format: C.countFormat, $0.0, T.count($0.1)) }
            + [review.longestLongMeters.map { String(format: C.longestFormat, TrainerText.kilometersNumber($0)) }].compactMap { $0 }
    }
}

private extension String {
    var capitalizedFirst: String { prefix(1).uppercased() + dropFirst() }
}
