import GarminAPI
import FITReader
import Foundation
import Insights
import Metrics
import Observation
import os
import Storage
import SwiftData
import TrainingCore
import WorkoutAnalysis

@MainActor @Observable final class RaceListModel {
    typealias C = RacesConstants

    let today: Day
    @ObservationIgnored private let container: ModelContainer
    @ObservationIgnored private let confirmAnswer: RaceAnswer
    @ObservationIgnored private let declineAnswer: RaceAnswer
    @ObservationIgnored private let onChange: @MainActor () -> Void
    @ObservationIgnored private let snapshots: ScreenSnapshotStore?
    private(set) var candidates: [RaceCandidate] = []
    private(set) var upcoming: [RaceRowData] = []
    private(set) var completed: [RaceRowData] = []
    private(set) var summaries: [UUID: CompletedRaceSummary] = [:]
    private(set) var target: RaceTargetData?
    private(set) var targetWeather: RaceWeatherReading?
    private(set) var garmin = GarminRaceSuggestions()
    @ObservationIgnored private var garminEvents: [GarminRaceEvent] = []
    @ObservationIgnored private let garminLinks = GarminRaceLinkStore()
    private(set) var goals: [GoalSnapshot] = []
    private(set) var isLoaded = false
    private(set) var isStale = false
    private(set) var answerFailed = false

    init(
        container: ModelContainer,
        today: Day,
        confirmAnswer: @escaping RaceAnswer = { try confirmRace(activityId: $0, in: $1) },
        declineAnswer: @escaping RaceAnswer = { try declineRace(activityId: $0, in: $1) },
        onChange: @escaping @MainActor () -> Void = {},
        snapshots: ScreenSnapshotStore? = nil
    ) {
        self.snapshots = snapshots
        self.onChange = onChange
        self.container = container
        self.today = today
        self.confirmAnswer = confirmAnswer
        self.declineAnswer = declineAnswer
    }

    static func restored(container: ModelContainer, snapshots: ScreenSnapshotStore, onChange: @escaping @MainActor () -> Void = {}) async -> RaceListModel? {
        guard let snapshot = await snapshots.read(RaceListSnapshot.self, for: .raceList) else { return nil }
        let model = RaceListModel(container: container, today: snapshot.today, onChange: onChange, snapshots: snapshots)
        model.apply(snapshot.load)
        model.isStale = true
        return model
    }

    func load() async {
        let container = container
        let today = today
        let result = await Task.detached(priority: .userInitiated) {
            Self.compute(container: container, today: today)
        }.value
        guard !Task.isCancelled else { return }
        apply(result)
        isStale = false
        await snapshots?.write(RaceListSnapshot(today: today, load: result), for: .raceList)
        refreshGarmin()
        await loadTargetWeather()
    }

    func loadGarmin(client: GarminAccountClient?) async {
        guard let client, let events = await GarminRaceEventCache.shared.events(client: client, today: today) else { return }
        guard !Task.isCancelled else { return }
        garminEvents = events
        refreshGarmin()
    }

    func refreshGarmin() {
        garmin = GarminRaceSuggestionBuilder.build(events: garminEvents, races: knownRaces(), links: garminLinks.load())
    }

    func ignore(_ event: GarminRaceEvent) {
        garminLinks.decline(event.id)
        refreshGarmin()
    }

    func keep(_ change: GarminRaceChange) {
        garminLinks.acknowledge(change.event)
        refreshGarmin()
    }

    func apply(_ change: GarminRaceChange) async {
        let id = change.raceId
        var descriptor = FetchDescriptor<RaceRecord>(predicate: #Predicate { $0.id == id && $0.deletedAt == nil })
        descriptor.fetchLimit = 1
        let context = container.mainContext
        guard let race = try? context.fetch(descriptor).first else { return }
        if race.day != change.event.day {
            race.frozenTargetSeconds = nil
            race.frozenTargetDay = nil
        }
        race.day = change.event.day
        race.startTime = change.event.startTime ?? race.startTime
        if let meters = change.event.distanceMeters { race.distance = meters }
        race.updatedAt = .now
        guard (try? context.save()) != nil else { return }
        garminLinks.acknowledge(change.event)
        onChange()
        await load()
    }

    private func knownRaces() -> [KnownRace] {
        let races = (try? container.mainContext.fetch(FetchDescriptor<RaceRecord>(predicate: #Predicate { $0.deletedAt == nil }))) ?? []
        return races.map { KnownRace(id: $0.id, name: $0.name, day: $0.day, startTime: $0.startTime, distance: $0.distance) }
    }

    private func loadTargetWeather() async {
        guard let target, let prediction = target.predictionSeconds else {
            targetWeather = nil
            return
        }
        let id = target.id
        var descriptor = FetchDescriptor<RaceRecord>(predicate: #Predicate { $0.id == id && $0.deletedAt == nil })
        descriptor.fetchLimit = 1
        guard let race = try? container.mainContext.fetch(descriptor).first, let day = Day(iso: race.day) else { return }
        let reading = await RaceWeatherLookup.reading(
            day: day, startTime: race.startTime, gpx: race.gpxData, city: race.city, predictionSeconds: prediction, today: today
        )
        guard !Task.isCancelled else { return }
        targetWeather = reading
    }

    private func apply(_ result: RaceListLoad) {
        candidates = result.candidates
        upcoming = result.upcoming
        completed = result.completed
        summaries = result.summaries
        target = result.target
        goals = result.goals
        isLoaded = true
    }

    func confirm(_ activityId: Int64) async {
        answer(activityId, with: confirmAnswer, action: "confirmar")
        await load()
    }

    func decline(_ activityId: Int64) async {
        answer(activityId, with: declineAnswer, action: "recusar")
        await load()
    }

    private func answer(_ activityId: Int64, with answer: RaceAnswer, action: String) {
        do {
            try answer(activityId, container.mainContext)
            answerFailed = false
            onChange()
        } catch {
            answerFailed = true
            C.logger.error("Falha ao \(action, privacy: .public) prova da atividade \(activityId, privacy: .private): \(String(describing: error), privacy: .private)")
        }
    }

    func linkResult(raceId: UUID, activityId: Int64) {
        let context = container.mainContext
        var descriptor = FetchDescriptor<RaceRecord>(predicate: #Predicate { $0.id == raceId && $0.deletedAt == nil })
        descriptor.fetchLimit = 1
        guard let race = try? context.fetch(descriptor).first else { return }
        race.resultActivityId = activityId
        race.manuallyUnlinked = false
        race.updatedAt = .now
        guard (try? context.save()) != nil else { return }
        onChange()
    }

    func unlinkResult(raceId: UUID) {
        let context = container.mainContext
        var descriptor = FetchDescriptor<RaceRecord>(predicate: #Predicate { $0.id == raceId && $0.deletedAt == nil })
        descriptor.fetchLimit = 1
        guard let race = try? context.fetch(descriptor).first else { return }
        race.resultActivityId = nil
        race.manuallyUnlinked = true
        race.updatedAt = .now
        guard (try? context.save()) != nil else { return }
        onChange()
    }

    func resultOptions(for raceId: UUID) async -> [ResultOption] {
        let container = container
        return await Task.detached(priority: .userInitiated) {
            Self.options(container: container, raceId: raceId)
        }.value
    }

    nonisolated private static func options(container: ModelContainer, raceId: UUID) -> [ResultOption] {
        let context = ModelContext(container)
        var descriptor = FetchDescriptor<RaceRecord>(predicate: #Predicate { $0.id == raceId && $0.deletedAt == nil })
        descriptor.fetchLimit = 1
        guard let race = (try? context.fetch(descriptor))?.first, let day = Day(iso: race.day) else { return [] }
        let lower = day.adding(days: -C.pickerWindowDays).chartDate
        let upper = day.adding(days: C.pickerWindowDays + 1).chartDate
        let records = ((try? context.fetch(FetchDescriptor<ActivityRecord>(
            predicate: #Predicate { $0.start >= lower && $0.start < upper },
            sortBy: [SortDescriptor(\.start)]
        ))) ?? []).filter { $0.hasStart && ActivityTypeKey.isRun($0.typeKey) }
        return records.map { record in
            ResultOption(
                activityId: record.activityId,
                title: record.displayTitle,
                dateText: WorkoutListModel.dateText(record.start),
                distanceText: record.distance.map(WorkoutListModel.distanceText) ?? "—",
                durationText: record.duration.map(WorkoutFormat.clock) ?? "—",
                isLinked: record.activityId == race.resultActivityId
            )
        }
    }

    nonisolated private static func compute(container: ModelContainer, today: Day) -> RaceListLoad {
        let context = ModelContext(container)
        let races = ((try? context.fetch(FetchDescriptor<RaceRecord>(predicate: #Predicate { $0.deletedAt == nil }))) ?? [])
            .compactMap { race in Day(iso: race.day).map { (race, $0) } }
            .sorted { $0.1 < $1.1 }
        let upcomingRaces = races.filter { $0.1 >= today }
        let pastRaces = races.filter { $0.1 < today }
        let linked = Set(races.compactMap { $0.0.resultActivityId })
        let candidates = resultCandidates(context: context, days: Set(pastRaces.map(\.1)), linked: linked)

        var summaries: [UUID: CompletedRaceSummary] = [:]
        var bestByDistance: [(distance: Double, seconds: Double)] = []
        for (race, day) in pastRaces {
            let info = info(race, day: day)
            let linkedCandidate = race.resultActivityId.flatMap { id in candidates.byId[id] }
            let suggestion = linkedCandidate == nil && race.resultActivityId == nil
                ? suggest(for: race.distance, on: day, in: candidates.unlinked)
                : nil
            let result = linkedCandidate ?? suggestion
            let previousBest = bestByDistance.filter { isSameDistance($0.distance, race.distance) }.map(\.seconds).min()
            let isPR = result.map { candidate in
                candidate.garminPR || previousBest.map { candidate.seconds < $0 } == true
            } ?? false
            if let result, linkedCandidate != nil {
                bestByDistance.append((race.distance, result.seconds))
            }
            let splits = result.map { splitsFor(activityId: $0.activityId, context: context, race: race) } ?? []
            summaries[race.id] = CompletedRaceSummary(
                info: info,
                resultSeconds: result?.seconds,
                resultActivityId: result?.activityId,
                resultIsSuggestion: suggestion != nil,
                eveSeconds: race.frozenTargetSeconds,
                isPR: isPR && linkedCandidate != nil,
                splits: splits,
                lesson: RaceLesson.columns(resultSeconds: result?.seconds, goalSeconds: race.goalSeconds, eveSeconds: race.frozenTargetSeconds, splits: splits)
            )
        }

        let upcomingRows = upcomingRaces.map { race, day in
            RaceRowData(
                id: race.id,
                name: race.name,
                dateText: RacesText.dateText(day),
                distanceText: RacesText.distanceText(race.distance),
                priority: race.priorityLevel.rawValue,
                detailText: TodayText.countdown(days: today.days(until: day), priority: race.priorityLevel.rawValue),
                resultText: race.goalSeconds.map { "\(TodayConstants.goalPrefix) \(TodayText.goalClock($0))" },
                isPR: false,
                isUpcoming: true
            )
        }
        let completedRows = pastRaces.reversed().map { race, day in
            let summary = summaries[race.id]
            return RaceRowData(
                id: race.id,
                name: race.name,
                dateText: RacesText.dateText(day),
                distanceText: RacesText.distanceText(race.distance),
                priority: race.priorityLevel.rawValue,
                detailText: summary?.resultVsGoalPhrase,
                resultText: summary?.resultSeconds.map(WorkoutFormat.clock) ?? C.noResult,
                isPR: summary?.isPR ?? false,
                isUpcoming: false
            )
        }
        let pending = (try? raceCandidates(in: context, today: today)) ?? []
        return RaceListLoad(
            candidates: pending, upcoming: upcomingRows, completed: completedRows, summaries: summaries,
            target: upcomingRaces.first.map { target($0.0, day: $0.1, context: context, today: today) },
            goals: (try? goalSnapshots(context: context, today: today)) ?? []
        )
    }

    nonisolated private static func target(_ race: RaceRecord, day: Day, context: ModelContext, today: Day) -> RaceTargetData {
        let efforts = (try? raceEfforts(context: context, today: today)) ?? []
        let outlook = raceOutlook(distance: race.distance, raceDay: day, goalSeconds: race.goalSeconds, efforts: efforts, today: today)
        return RaceTargetBuilder.target(info(race, day: day), todayPrediction: outlook.today, raceDayPrediction: outlook.raceDay?.mid, today: today)
    }

    nonisolated static func info(_ race: RaceRecord, day: Day) -> RaceInfo {
        RaceInfo(
            id: race.id, name: race.name, day: day, distance: race.distance, goalSeconds: race.goalSeconds,
            priority: race.priorityLevel, city: race.city, startTime: race.startTime
        )
    }

    nonisolated private static func resultCandidates(
        context: ModelContext, days: Set<Day>, linked: Set<Int64>
    ) -> (byId: [Int64: RaceResultCandidate], unlinked: [RaceResultCandidate]) {
        let ids = Array(linked)
        var records = (try? context.fetch(FetchDescriptor<ActivityRecord>(predicate: #Predicate { ids.contains($0.activityId) }))) ?? []
        for day in days {
            let lower = day.chartDate
            let upper = day.adding(days: 1).chartDate
            records += (try? context.fetch(FetchDescriptor<ActivityRecord>(predicate: #Predicate { $0.start >= lower && $0.start < upper }))) ?? []
        }
        records = records.filter { ActivityTypeKey.isRun($0.typeKey) }
        let candidates = records.compactMap { record -> RaceResultCandidate? in
            guard let seconds = record.duration, seconds > 0, let distance = record.distance, distance > 0 else { return nil }
            let day = record.localDay.flatMap(Day.init(iso:)) ?? Day.today(now: record.start)
            return RaceResultCandidate(activityId: record.activityId, day: day, distance: distance, seconds: seconds, garminPR: record.pr == true)
        }
        return (
            Dictionary(candidates.map { ($0.activityId, $0) }, uniquingKeysWith: { first, _ in first }),
            candidates.filter { !linked.contains($0.activityId) }
        )
    }

    nonisolated private static func suggest(for distance: Double, on day: Day, in candidates: [RaceResultCandidate]) -> RaceResultCandidate? {
        candidates
            .filter { $0.day == day && distance > 0 && abs($0.distance - distance) / distance <= C.resultDistanceTolerance }
            .min { abs($0.distance - distance) < abs($1.distance - distance) }
    }

    nonisolated private static func isSameDistance(_ a: Double, _ b: Double) -> Bool {
        b > 0 && abs(a - b) / b <= C.sameDistanceTolerance
    }

    nonisolated private static func splitsFor(activityId: Int64, context: ModelContext, race: RaceRecord) -> [RaceSplit] {
        var descriptor = FetchDescriptor<ActivityRecord>(predicate: #Predicate { $0.activityId == activityId })
        descriptor.fetchLimit = 1
        guard let record = (try? context.fetch(descriptor))?.first, record.samplesData != nil else { return [] }
        let samples = SampleStore.samples(record)
        let planned = race.frozenTargetSeconds.map {
            paceStrategy(goalSeconds: $0, distance: race.distance, profile: race.gpxData.flatMap { try? gpxProfile($0) }, manual: race.manualPaces)
        } ?? []
        return kilometerSplits(samples, zones: nil).enumerated().compactMap { index, block in
            guard block.distance > 0 else { return nil }
            return RaceSplit(
                index: index,
                distance: block.distance,
                pace: block.seconds / (block.distance / C.metersPerKm),
                planned: planned.first { $0.index == index }?.pace
            )
        }
    }
}
