import Foundation
import Insights
import Metrics
import Narrative
import Reports
import Observation
import Storage
import SwiftData
import LoopCore

@MainActor @Observable final class EvolutionModel {
    typealias C = EvolutionConstants

    let today: Day
    let cards: [MetricKind] = C.cardKinds
    @ObservationIgnored private let container: ModelContainer
    @ObservationIgnored private let snapshots: ScreenSnapshotStore?
    @ObservationIgnored let reportMemo = ReportMemo()
    @ObservationIgnored private var overview: EvolutionOverview?
    private(set) var overall = OverallState(indicators: [], facts: .empty)
    private(set) var overallSentence = ""
    private(set) var outlook = TodaySummary.empty.race
    private(set) var raceContext = RaceContext()
    private(set) var cardData: [MetricKind: MetricCardData] = [:]
    private(set) var period: MetricPeriod
    let planStart: Day?
    private(set) var heatmap: [Day: Double] = [:]
    private(set) var strengthDays: Set<Day> = []
    private(set) var zoneWeeks: [ZoneWeek] = []
    private(set) var records: [PersonalRecord] = []
    private(set) var isLoaded = false
    private(set) var isLoadingCards = false
    private(set) var isStale = false

    init(
        container: ModelContainer, today: Day, period: MetricPeriod = C.defaultPeriod, planStart: Day? = nil,
        snapshots: ScreenSnapshotStore? = nil
    ) {
        self.container = container
        self.today = today
        self.period = MetricPeriodOption.available(period, planStart: planStart)
        self.planStart = planStart
        self.snapshots = snapshots
    }

    static func restored(container: ModelContainer, snapshots: ScreenSnapshotStore, planStart: Day?) async -> EvolutionModel? {
        guard let snapshot = await snapshots.read(EvolutionSnapshot.self, for: .evolution),
              MetricPeriodOption.available(snapshot.period, planStart: planStart) == snapshot.period else { return nil }
        let model = EvolutionModel(
            container: container, today: snapshot.today, period: snapshot.period, planStart: planStart, snapshots: snapshots
        )
        model.apply(snapshot.overview)
        model.cardData = snapshot.cards
        model.isStale = true
        return model
    }

    func load() async {
        let container = container
        let today = today
        let memo = reportMemo
        let overview = await Task.detached(priority: .userInitiated) {
            Self.computeOverview(container: container, today: today, memo: memo)
        }.value
        guard !Task.isCancelled else { return }
        apply(overview)
        await loadCards(for: period)
    }

    private func apply(_ overview: EvolutionOverview) {
        self.overview = overview
        overall = overview.overall
        heatmap = overview.heatmap
        strengthDays = overview.strengthDays ?? []
        zoneWeeks = overview.zoneWeeks
        records = overview.records
        outlook = overview.outlook
        raceContext = overview.race
        overallSentence = TemplateInsightNarrator.overallSentence(sentenceFacts)
        isLoaded = true
    }

    func select(period newPeriod: MetricPeriod) async {
        guard newPeriod != period else { return }
        period = newPeriod
        await loadCards(for: newPeriod)
    }

    func refreshSentence() async {
        let sentence = await makeInsightNarrator().overallSentence(sentenceFacts)
        guard !Task.isCancelled, !sentence.isEmpty else { return }
        overallSentence = sentence
    }

    private var sentenceFacts: OverallFacts {
        var facts = overall.facts
        facts.worsenedNote = EvolutionText.worsenedNote(overall: overall, outlook: outlook)
        return facts
    }

    var verdictTitle: String { EvolutionText.verdictTitle(overall.facts.verdict) }

    var indicators: [IndicatorDumbbellData] {
        EvolutionText.dumbbells(overall: overall, outlook: outlook)
    }

    var heatmapColumns: [[HeatmapCell]] {
        let weeks = C.heatmapWeeks
        let first = today.weekStart.adding(days: -(weeks - 1) * 7)
        let peak = max(heatmap.values.max() ?? 0, 1)
        return (0..<weeks).map { week in
            (0..<7).map { weekday in
                let day = first.adding(days: week * 7 + weekday)
                let km = heatmap[day] ?? 0
                return HeatmapCell(day: day, kilometers: km, level: km / peak, isFuture: day > today, isStrength: strengthDays.contains(day))
            }
        }
    }

    func chart(for kind: MetricKind) -> MetricChartData? {
        cardData[kind]?.chart
    }

    private func loadCards(for requested: MetricPeriod) async {
        isLoadingCards = true
        let container = container
        let today = today
        let kinds = cards
        let memo = reportMemo
        let planStart = planStart
        let data = await Task.detached(priority: .userInitiated) {
            Self.computeCards(container: container, today: today, period: requested, planStart: planStart, kinds: kinds, memo: memo)
        }.value
        guard !Task.isCancelled, requested == period else { return }
        cardData = data
        isLoadingCards = false
        isStale = false
        if let snapshots, let overview {
            await snapshots.write(EvolutionSnapshot(today: today, period: requested, overview: overview, cards: data), for: .evolution)
        }
    }

    nonisolated private static func computeOverview(container: ModelContainer, today: Day, memo: ReportMemo) -> EvolutionOverview {
        let context = ModelContext(container)
        let overall = (try? overallState(context: context, today: today, memo: memo)) ?? OverallState(indicators: [], facts: .empty)
        let outlook = (try? raceOutlook(context: context, today: today, memo: memo)) ?? TodaySummary.empty.race
        let target = (try? targetRace(in: context, today: today)) ?? nil
        let race = RaceContext(
            countdownDays: target.flatMap { Day(iso: $0.day) }.map { today.days(until: $0) },
            priority: target?.priorityLevel.rawValue
        )
        let heatmap = (try? activityHeatmap(context: context, today: today, weeks: C.heatmapWeeks)) ?? [:]
        let activities = ((try? context.fetch(FetchDescriptor<ActivityRecord>())) ?? []).filter(\.hasStart)
        let runs = activities.filter { ActivityTypeKey.isRun($0.typeKey) }
        let heatmapStart = today.weekStart.adding(days: -(C.heatmapWeeks - 1) * 7)
        let strengthDays = Set(activities.filter { ActivityTypeKey.isStrength($0.typeKey) }.map { Day.today(now: $0.start) }.filter { $0 >= heatmapStart })
        return EvolutionOverview(
            overall: overall, heatmap: heatmap, outlook: outlook, race: race, markers: raceMarkers(context: context),
            zoneWeeks: EvolutionExtras.zoneWeeks(runs, today: today),
            records: EvolutionExtras.records(runs),
            strengthDays: strengthDays
        )
    }

    nonisolated private static func computeCards(
        container: ModelContainer, today: Day, period: MetricPeriod, planStart: Day?, kinds: [MetricKind], memo: ReportMemo
    ) -> [MetricKind: MetricCardData] {
        let context = ModelContext(container)
        let raceDay = ((try? targetRace(in: context, today: today)) ?? nil).flatMap { Day(iso: $0.day) }
        var result: [MetricKind: MetricCardData] = [:]
        for kind in kinds {
            guard !Task.isCancelled else { break }
            guard let series = try? metricSeries(kind, context: context, today: today, period: period, planStart: planStart, memo: memo) else { continue }
            result[kind] = MetricCardData(
                kind: kind,
                stats: series.stats,
                chart: MetricChartData.make(series: series, markers: [], raceDay: raceDay, today: today, compact: true),
                monthly: series.monthly.suffix(C.monthlyBars).map { MonthlyMean(date: $0.0.chartDate, value: $0.1) },
                garmin: (try? latestGarminPrediction(kind, context: context, today: today)) ?? nil
            )
        }
        return result
    }

    nonisolated static func raceMarkers(context: ModelContext) -> [RaceMarker] {
        let races = (try? context.fetch(FetchDescriptor<RaceRecord>(predicate: #Predicate { $0.deletedAt == nil }))) ?? []
        return races.compactMap { race in Day(iso: race.day).map { RaceMarker(day: $0, name: race.name) } }
            .sorted { $0.day < $1.day }
    }
}
