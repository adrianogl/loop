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
    private(set) var overallPeriod: MetricPeriod
    let planStart: Day?
    private(set) var heatmap: [Day: Double] = [:]
    private(set) var strengthDays: Set<Day> = []
    private(set) var volume = EvolutionVolume.empty
    private(set) var racePoints: [ChartPoint] = []
    private(set) var firstWeek: Day?
    private(set) var zoneWeeks: [ZoneWeek] = []
    private(set) var zoneShift: ZoneShift?
    private(set) var hasChosenPeriod: Bool
    private(set) var sameEffort = SameEffortReport.empty
    private(set) var records: [PersonalRecord] = []
    private(set) var isLoaded = false
    private(set) var isLoadingPeriod = false
    private(set) var isStale = false

    init(
        container: ModelContainer, today: Day, period: MetricPeriod = C.defaultPeriod, planStart: Day? = nil,
        hasChosenPeriod: Bool = false, snapshots: ScreenSnapshotStore? = nil
    ) {
        self.hasChosenPeriod = hasChosenPeriod
        self.container = container
        self.today = today
        let available = MetricPeriodOption.available(period, planStart: planStart)
        self.period = available
        overallPeriod = available
        self.planStart = planStart
        self.snapshots = snapshots
    }

    static func restored(container: ModelContainer, snapshots: ScreenSnapshotStore, planStart: Day?) async -> EvolutionModel? {
        guard let snapshot = await snapshots.read(EvolutionSnapshot.self, for: .evolution),
              MetricPeriodOption.opening == snapshot.period else { return nil }
        let model = EvolutionModel(
            container: container, today: snapshot.today, period: snapshot.period, planStart: planStart, snapshots: snapshots
        )
        model.apply(snapshot.overview)
        model.cardData = snapshot.cards
        model.isStale = true
        return model
    }

    func load() async {
        let requested = period
        isLoadingPeriod = true
        let container = container
        let today = today
        let memo = reportMemo
        let planStart = planStart
        let kinds = cards
        let overview = await Task.detached(priority: .userInitiated) {
            Self.computeOverview(container: container, today: today, period: requested, planStart: planStart, memo: memo)
        }.value
        guard !Task.isCancelled, requested == period else { return }
        if !isLoaded { apply(overview) }
        let data = await Task.detached(priority: .userInitiated) {
            Self.computeCards(container: container, today: today, period: requested, planStart: planStart, kinds: kinds, memo: memo)
        }.value
        guard !Task.isCancelled, requested == period else { return }
        apply(overview)
        cardData = data
        isLoadingPeriod = false
        isStale = false
        guard requested == MetricPeriodOption.opening else { return }
        await snapshots?.write(EvolutionSnapshot(today: today, period: requested, overview: overview, cards: data), for: .evolution)
    }

    private func apply(_ overview: EvolutionOverview) {
        self.overview = overview
        overall = overview.overall
        overallPeriod = period
        heatmap = overview.heatmap
        strengthDays = overview.strengthDays
        volume = overview.volume
        racePoints = overview.racePoints
        firstWeek = overview.firstWeek
        zoneWeeks = overview.zoneWeeks
        zoneShift = overview.zoneShift
        sameEffort = overview.sameEffort
        records = overview.records
        outlook = overview.outlook
        raceContext = overview.race
        overallSentence = TemplateInsightNarrator.overallSentence(sentenceFacts)
        isLoaded = true
    }

    func select(period newPeriod: MetricPeriod) async {
        guard newPeriod != period else { return }
        period = newPeriod
        hasChosenPeriod = true
        await load()
    }

    func refreshSentence() async {
        guard SameEffortText.headline(sameEffort, period: overallPeriod) == nil else { return }
        let facts = sentenceFacts
        let requested = overallPeriod
        let sentence = await makeInsightNarrator().overallSentence(facts)
        guard !Task.isCancelled, !sentence.isEmpty, requested == overallPeriod, facts == sentenceFacts else { return }
        overallSentence = sentence
    }

    private var sentenceFacts: OverallFacts {
        var facts = overall.facts
        facts.worsenedNote = EvolutionText.worsenedNote(overall: overall, outlook: outlook)
        return facts
    }

    var chatPeriod: EvolutionChatPeriod {
        EvolutionChatPeriod(
            windowStart: overallPeriod.windowStart(today: today, planStart: planStart), comparison: overallPeriod.comparisonDay(today: today, planStart: planStart, firstRun: firstWeek)
        )
    }

    var isOpeningPeriod: Bool { overallPeriod == MetricPeriodOption.opening }

    var verdictTitle: String { EvolutionText.verdictTitle(overall.facts, period: overallPeriod) }

    var headline: SameEffortHeadline {
        SameEffortText.headline(sameEffort, period: overallPeriod)
            ?? SameEffortHeadline(primary: EvolutionSummaryText.headlinePrimary(verdictTitle), secondary: overallSentence)
    }

    var unexplainedIndicators: [IndicatorDumbbellData] {
        let shown = EvolutionBlocks.sameEffortIndicators(sameEffort)
        return indicators.filter { !shown.contains($0.kind) }
    }

    var indicators: [IndicatorDumbbellData] {
        EvolutionText.dumbbells(overall: overall, outlook: outlook)
    }

    var heatmapColumns: [[HeatmapCell]] {
        guard let first = firstWeek else { return [] }
        let raceDay = overallPeriod == .plan ? upcomingRaceDay : nil
        let weeks = first.days(until: max(today, raceDay ?? today).weekStart) / 7 + 1
        let peak = max(heatmap.values.max() ?? 0, 1)
        return (0..<weeks).map { week in
            (0..<7).map { weekday in
                let day = first.adding(days: week * 7 + weekday)
                let km = heatmap[day] ?? 0
                return HeatmapCell(day: day, kilometers: km, level: km / peak, isFuture: day > (raceDay.map { max($0, today) } ?? today), isStrength: strengthDays.contains(day), isRace: day == raceDay)
            }
        }
    }

    var heatmapWeeks: Int {
        firstWeek.map { $0.days(until: today.weekStart) / 7 + 1 } ?? 0
    }

    var strengthWeeks: [EvolutionStrengthWeek] {
        guard let first = firstWeek, !strengthDays.isEmpty else { return [] }
        let counts = Dictionary(grouping: strengthDays, by: \.weekStart).mapValues(\.count)
        return (0..<heatmapWeeks).map { index in
            let start = first.adding(days: index * 7)
            return EvolutionStrengthWeek(start: start, count: counts[start] ?? 0)
        }
    }

    private var upcomingRaceDay: Day? {
        raceContext.countdownDays.flatMap { $0 > 0 ? today.adding(days: $0) : nil }
    }

    func chart(for kind: MetricKind) -> MetricChartData? {
        cardData[kind]?.chart
    }

    func distances(goals: [GoalSnapshot]) -> [EvolutionDistance] {
        EvolutionDistances.make(distanceSource(goals: goals))
    }

    func forecastReference(meters: Double, goals: [GoalSnapshot]) -> ForecastReference {
        EvolutionDistances.reference(meters: meters, source: distanceSource(goals: goals))
    }

    private func distanceSource(goals: [GoalSnapshot]) -> EvolutionDistanceSource {
        EvolutionDistanceSource(
            outlook: outlook, raceDay: raceContext.countdownDays.map { today.adding(days: $0) }, racePoints: racePoints,
            cards: cardData, goals: goals, records: records, today: today
        )
    }

    nonisolated private static func computeOverview(
        container: ModelContainer, today: Day, period: MetricPeriod, planStart: Day?, memo: ReportMemo
    ) -> EvolutionOverview {
        let context = ModelContext(container)
        let activities = ((try? context.fetch(FetchDescriptor<ActivityRecord>())) ?? []).filter(\.hasStart)
        let runs = activities.filter { ActivityTypeKey.isRun($0.typeKey) }
        let firstRun = runs.map { Day.today(now: $0.start) }.min()
        let comparison = period.comparisonDay(today: today, planStart: planStart, firstRun: firstRun)
        let overall = (try? overallState(context: context, today: today, comparedWith: comparison, memo: memo)) ?? OverallState(indicators: [], facts: .empty)
        let outlook = (try? raceOutlook(context: context, today: today, memo: memo)) ?? TodaySummary.empty.race
        let target = (try? targetRace(in: context, today: today)) ?? nil
        let race = RaceContext(
            countdownDays: target.flatMap { Day(iso: $0.day) }.map { today.days(until: $0) },
            priority: target?.priorityLevel.rawValue
        )
        let windowStart = period.windowStart(today: today, planStart: planStart) ?? firstRun ?? today
        let firstWeek = EvolutionVolumeBuilder.firstWeek(windowStart: windowStart, period: period)
        let weeks = firstWeek.days(until: today.weekStart) / 7 + 1
        let heatmap = (try? activityHeatmap(context: context, today: today, weeks: weeks)) ?? [:]
        let strengthDays = Set(activities.filter { ActivityTypeKey.isStrength($0.typeKey) }.map { Day.today(now: $0.start) }.filter { $0 >= firstWeek })
        let kilometers = runs.reduce(into: [Day: Double]()) { result, run in
            result[Day.today(now: run.start), default: 0] += (run.distance ?? 0) / EvolutionSummaryConstants.metersPerKilometer
        }
        let raceHistory = target == nil ? PredictionHistory() : (try? racePredictionHistory(
            distance: outlook.distance, context: context, today: today, period: period, planStart: planStart, memo: memo
        )) ?? PredictionHistory()
        let zones = (try? runZoneSeconds(runs, context: context, today: today)) ?? []
        return EvolutionOverview(
            overall: overall, heatmap: heatmap, outlook: outlook, race: race, markers: raceMarkers(context: context),
            zoneWeeks: EvolutionExtras.zoneWeeks(zones, today: today),
            zoneShift: Insights.zoneShift(
                runs: zones, windowStart: windowStart, today: today
            ),
            records: EvolutionExtras.records(runs),
            strengthDays: strengthDays,
            volume: EvolutionVolumeBuilder.make(kilometers: kilometers, windowStart: windowStart, period: period, today: today),
            racePoints: EvolutionForecastSeries.line(raceHistory.points, events: raceHistory.events),
            firstWeek: firstWeek,
            sameEffort: (try? sameEffortReport(context: context, today: today, period: period, planStart: planStart)) ?? .empty
        )
    }

    nonisolated private static func computeCards(
        container: ModelContainer, today: Day, period: MetricPeriod, planStart: Day?, kinds: [MetricKind], memo: ReportMemo
    ) -> [MetricKind: MetricCardData] {
        let context = ModelContext(container)
        var result: [MetricKind: MetricCardData] = [:]
        for kind in kinds {
            guard !Task.isCancelled else { break }
            guard let series = try? metricSeries(kind, context: context, today: today, period: period, planStart: planStart, memo: memo) else { continue }
            result[kind] = MetricCardData(
                kind: kind,
                stats: series.stats,
                chart: MetricChartData.make(series: series, markers: [], today: today, compact: true),
                monthly: series.monthly.suffix(C.monthlyBars).map { MonthlyMean(date: $0.0.chartDate, value: $0.1) },
                garmin: (try? latestGarminPrediction(kind, context: context, today: today)) ?? nil,
                points: kind.predictionMeters == nil ? nil : EvolutionForecastSeries.line(series.points, events: series.events)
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
