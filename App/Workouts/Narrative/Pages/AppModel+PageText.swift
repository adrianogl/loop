import Foundation
import Insights
import LoopCore
import Reports
import Storage
import SwiftData

extension AppModel {
    var closedWeekStart: Day {
        max(
            PageSource.closedWeek(today: Day.today(), published: WeeklyPublishStore(defaults: trainer.defaults).publishedWeek()),
            trainer.lastClosedStart
        )
    }

    func weekSource(_ start: Day, report: WeeklyReport? = nil) async -> PageSource? {
        guard let review = await closedWeekReview(start, report: report) else { return nil }
        let end = start.adding(days: WeeklyPublishConstants.lastDayOffset)
        let sharing = await sharedHistory().map { history in
            WeekPageSharing(
                runs: history.sharesRuns(since: start, until: end),
                load: history.sharesRuns(since: start.adding(days: -WeeklyPublishConstants.loadDays), until: end),
                readiness: history.sharesReadiness(from: start, to: end), nights: history.sharesNights(from: start, to: end), scores: history.scores
            )
        } ?? WeekPageSharing()
        return .week(start, review: review, sharing: sharing, isLast: start == closedWeekStart)
    }

    func writeClosedWeek() async {
        let start = closedWeekStart
        guard gemini.isOn, pages.isActive(), pages.saved(.week, key: start.iso) == nil, !pages.isTried(.week, key: start.iso) else { return }
        guard let source = await weekSource(start), source.canSend else { return }
        await pages.open(source)
    }

    func raceFacts(_ summary: CompletedRaceSummary) async -> RacePageFacts {
        let container = container
        let history = await sharedHistory()
        return await Task.detached(priority: .userInitiated) { RacePageFacts.load(summary, container: container, history: history, today: Day.today()) }.value
    }

    func eveSource(_ input: EvePageInput) async -> PageSource? {
        await PageSource.eve(input, history: sharedHistory())
    }

    func cycleSource(_ review: TrainerCycleReview) async -> PageSource {
        await .cycle(review, sharing: sharedHistory().map { CyclePageSharing(review, history: $0) } ?? CyclePageSharing())
    }

    func sharedHistory() async -> SharedHistory? {
        let container = container
        let watch = watchKind
        return await Task.detached(priority: .userInitiated) { NarrativeSharing.history(container: container, watch: watch) }.value
    }
}

extension CyclePageSharing {
    init(_ review: TrainerCycleReview, history: SharedHistory) {
        self.init(
            runs: history.sharesRuns(since: review.first, until: review.last),
            predictions: history.sharesRuns(since: CalculationHistory.predictionStart(on: review.first), until: review.last),
            readiness: history.sharesReadiness(from: review.first, to: review.last)
        )
    }
}

extension RacePageFacts {
    static func load(_ summary: CompletedRaceSummary, container: ModelContainer, history: SharedHistory?, today: Day) -> RacePageFacts {
        guard let activityId = summary.resultActivityId else { return RacePageFacts() }
        let splits = DetailedNarrativeSource.load(activityId: activityId, container: container, watch: nil)?.analysis.splits ?? []
        let day = summary.info.day
        return RacePageFacts(
            climbs: Dictionary(splits.map { ($0.km, $0.climb) }, uniquingKeysWith: { first, _ in first }),
            heartRates: Dictionary(splits.compactMap { split in split.heartRate.map { (split.km, $0) } }, uniquingKeysWith: { first, _ in first }),
            sharesRun: DetailedNarrativePrivacy.canSend(activityId),
            sharesPrediction: history?.sharesRuns(since: CalculationHistory.predictionStart(on: day.adding(days: -1)), until: day) ?? false,
            sharesRecord: history?.sharesRuns(since: nil, until: day) ?? false,
            isRecent: day.days(until: today) <= DetailedNarrativeConstants.recentDays
        )
    }
}
