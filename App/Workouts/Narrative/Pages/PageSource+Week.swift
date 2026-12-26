import Foundation
import Insights
import LoopCore

struct WeekPageSharing: Equatable, Sendable {
    var runs = false
    var load = false
    var readiness = false
    var nights = false
    var scores = false
}

extension PageSource {
    private typealias C = WeekPageConstants

    static func week(_ start: Day, review: WeeklyReviewInput, sharing: WeekPageSharing, isLast: Bool) -> PageSource {
        let drafts = [C.outcome: WeeklyReview.outcome(review), C.body: WeeklyReview.body(review)]
        let shared = shared(review, sharing: sharing)
        let sharedBody = WeeklyReview.body(shared)
        let keys = [C.outcome] + (sharedBody.isEmpty ? [] : [C.body])
        let localOnly = drafts[C.body]?.isEmpty == false && sharedBody.isEmpty ? [PagePart(key: C.body, guide: "", draft: drafts[C.body] ?? "")] : []
        var source = PageSource(kind: .week, key: start.iso, version: version(review), canSend: sharing.runs && isLast && review.runs > 0)
        source.parts = keys.map { PagePart(key: $0, guide: C.guides[$0] ?? "", draft: drafts[$0] ?? "") } + localOnly
        source.facts = totals(review) + shared.days.compactMap(day) + [WeeklyReview.outcome(shared), sharedBody].filter { !$0.isEmpty }
        return source
    }

    private static func version(_ review: WeeklyReviewInput) -> String {
        [
            WeeklyReview.km(review.doneKm), review.plannedKm.map(WeeklyReview.km) ?? "", String(review.runs),
            review.strength.map { "\($0.done)/\($0.planned)" } ?? "",
        ].joined(separator: "|")
    }

    private static func shared(_ review: WeeklyReviewInput, sharing: WeekPageSharing) -> WeeklyReviewInput {
        let recovery = review.recovery
        return WeeklyReviewInput(
            doneKm: review.doneKm, plannedKm: review.plannedKm, runs: review.runs, plannedRuns: review.plannedRuns,
            days: sharing.scores ? review.days : review.days.map(withoutScore), strength: review.strength,
            recovery: WeeklyReviewRecovery(
                readiness: sharing.readiness ? recovery.readiness : [], hrv: sharing.nights ? recovery.hrv : [], hrvRange: sharing.nights ? recovery.hrvRange : nil,
                sleepSeconds: sharing.nights ? recovery.sleepSeconds : [], load: sharing.load ? recovery.load : nil,
                previousLoad: sharing.load ? recovery.previousLoad : nil, acuteChronic: sharing.load ? recovery.acuteChronic : nil
            ),
            next: WeeklyReviewNext(index: nil, reason: nil, plannedKm: nil)
        )
    }

    private static func withoutScore(_ day: WeeklyReviewDay) -> WeeklyReviewDay {
        WeeklyReviewDay(weekday: day.weekday, noun: day.noun, kind: day.kind, plannedKm: day.plannedKm, doneKm: day.doneKm, status: day.status, offTarget: day.offTarget)
    }

    private static func totals(_ review: WeeklyReviewInput) -> [String] {
        [
            review.plannedKm.map { String(format: C.plannedDistanceFormat, WeeklyReview.km(review.doneKm), WeeklyReview.km($0)) }
                ?? String(format: C.distanceFormat, WeeklyReview.km(review.doneKm)),
            review.plannedRuns.map { String(format: C.plannedRunsFormat, review.runs, $0) } ?? String(format: C.runsFormat, review.runs),
            review.strength.map { String(format: C.strengthFormat, $0.done, $0.planned) },
            review.next.plannedKm.map { String(format: C.nextFormat, WeeklyReview.km($0)) },
        ].compactMap { $0 }
    }

    private static func day(_ day: WeeklyReviewDay) -> String? {
        guard day.plannedKm != nil || day.doneKm != nil else { return nil }
        let parts = [
            day.noun ?? C.defaultNoun, day.plannedKm.map { String(format: C.plannedPart, WeeklyReview.km($0)) },
            day.doneKm.map { String(format: C.donePart, WeeklyReview.km($0)) }, day.status == .missed ? C.missedPart : nil,
            day.score.map { String(format: C.scorePart, $0) }, day.offTarget ? C.offTargetPart : nil,
        ].compactMap { $0 }
        return String(format: C.dayFormat, day.weekday, parts.joined(separator: ", ")) + "."
    }
}
