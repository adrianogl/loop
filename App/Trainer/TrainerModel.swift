import Foundation
import GarminAPI
import Insights
import Metrics
import Observation
import Storage
import SwiftData
import TrainingCore

@MainActor @Observable final class TrainerModel {
    private(set) var plan: TrainerPlan? {
        didSet {
            reviewCache = nil
            weekRevision &+= 1
        }
    }
    private(set) var history = TrainerHistory(runs: []) { didSet { weekRevision &+= 1 } }
    private(set) var cycleHistory = TrainerHistory(runs: []) { didSet { reviewCache = nil } }
    private(set) var seenVersion: Int
    private(set) var isLoaded = false
    private(set) var isWorking = false
    var isSendingToGarmin = false
    private(set) var isAdjusting = false
    private(set) var saveFailed = false
    private(set) var externalWorkouts: [TrainerExternalWorkout] = []
    private(set) var standaloneStrength: [TrainerStrengthSession] = []
    private(set) var strengthPlan: StrengthPlan? { didSet { weekRevision &+= 1 } }
    private var weekRevision = 0
    private(set) var dismissedMigrationPlanId: String?
    private(set) var seenCycleEnd: Day?
    private(set) var keptDaysCycleEnd: Day?
    private(set) var cycleSummaries: [TrainerCycleSummary]
    private(set) var courseLibrary: CourseLibrary

    @ObservationIgnored let container: ModelContainer
    @ObservationIgnored var planZonesCache: (key: PlanZonesKey, value: PlanZones)?
    @ObservationIgnored var zoneTrendCache: (key: TrainerZoneTrendKey, value: TrainerZoneTrend)?
    @ObservationIgnored private let store: TrainerStore
    @ObservationIgnored private let today: @Sendable () -> Day
    @ObservationIgnored let defaults: UserDefaults
    @ObservationIgnored private let signalNotifier: TrainerSignalNotifier
    @ObservationIgnored private let changeNotifier: TrainerChangeNotifier
    @ObservationIgnored private let heatNotifier: LongHeatNotifier
    @ObservationIgnored let watchPendingNotifier: WatchPendingNotifier
    @ObservationIgnored var hasGarminAccount: @MainActor () -> Bool = { false }
    @ObservationIgnored let strengthPlanStore: StrengthPlanStore
    @ObservationIgnored let courseLibraryStore: CourseLibraryStore
    @ObservationIgnored let planEndScheduler: any NotificationScheduling
    @ObservationIgnored let canNotifyPlanEnd: Bool
    @ObservationIgnored let claudeStore: ClaudeStrengthStore
    @ObservationIgnored private var autoTask: Task<Void, Never>?
    @ObservationIgnored var planEndCheck: Task<Void, Never>?
    @ObservationIgnored private var settleWaiters: [CheckedContinuation<Void, Never>] = []
    @ObservationIgnored private var loadedStamp: Date?
    @ObservationIgnored private var reviewCache: (day: Day, review: TrainerCycleReview?)?
    @ObservationIgnored private var weekCache: (key: TrainerWeekSnapshotKey, value: TrainerWeekSnapshot)?
    @ObservationIgnored private let historyCache = TrainerHistoryCache()
    @ObservationIgnored private var noticeTask: Task<Void, Never>?
    @ObservationIgnored private var heatChecked: (day: Day, workout: TrainerWorkout?)?
    @ObservationIgnored var onChange: @MainActor () -> Void = {}
    @ObservationIgnored var onPlanChangeEmail: @MainActor () -> Void = {}
    @ObservationIgnored let planChangeEmails: PlanChangeEmailStore?

    init(
        container: ModelContainer, store: TrainerStore = TrainerStore(), today: @escaping @Sendable () -> Day = { Day.today() },
        defaults: UserDefaults = AccountScope.current.defaults, signalNotifier: TrainerSignalNotifier? = nil,
        changeNotifier: TrainerChangeNotifier? = nil, heatNotifier: LongHeatNotifier = LongHeatNotifier(),
        watchPendingNotifier: WatchPendingNotifier = WatchPendingNotifier(),
        strengthPlanStore: StrengthPlanStore = StrengthPlanStore(), courseLibraryStore: CourseLibraryStore = CourseLibraryStore(),
        claudeStore: ClaudeStrengthStore = ClaudeStrengthStore(),
        planEndScheduler: any NotificationScheduling = NoticeInboxScheduler.standard,
        canNotifyPlanEnd: Bool = StrengthPlanEndNotifier.runsOnPhone, planChangeEmails: PlanChangeEmailStore?? = nil
    ) {
        self.planChangeEmails = planChangeEmails ?? (StrengthPlanEndNotifier.runsOnPhone ? PlanChangeEmailStore(defaults: defaults) : nil)
        self.canNotifyPlanEnd = canNotifyPlanEnd
        self.planEndScheduler = planEndScheduler
        self.strengthPlanStore = strengthPlanStore
        self.claudeStore = claudeStore
        self.strengthPlan = strengthPlanStore.current()
        self.courseLibraryStore = courseLibraryStore
        self.courseLibrary = courseLibraryStore.library()
        self.container = container
        self.store = store
        self.today = today
        self.defaults = defaults
        self.signalNotifier = signalNotifier ?? TrainerSignalNotifier(defaults: defaults)
        self.changeNotifier = changeNotifier ?? TrainerChangeNotifier(defaults: defaults)
        self.heatNotifier = heatNotifier
        self.watchPendingNotifier = watchPendingNotifier
        self.dismissedMigrationPlanId = defaults.string(forKey: StrengthPlanUIConstants.migrationDismissedKey)
        self.seenVersion = store.seenVersion
        self.seenCycleEnd = store.seenCycleEnd
        self.keptDaysCycleEnd = store.keptDaysCycleEnd
        self.cycleSummaries = store.cycleSummaries()
        self.plan = store.load()
        self.loadedStamp = store.updatedAt()
    }

    var currentDay: Day { today() }

    var latestVersion: TrainerVersion? { plan?.versions.last }

    var cycleReview: TrainerCycleReview? {
        let day = currentDay
        let plan = plan
        let cycleHistory = cycleHistory
        if let cache = reviewCache, cache.day == day { return cache.review }
        let review = plan.flatMap { TrainerEngine.cycleReview(plan: $0, history: cycleHistory, today: day) }
        reviewCache = (day, review)
        return review
    }

    private var isActive: Bool { plan?.endedOn == nil }

    var hasActivePlan: Bool { plan != nil && isActive }

    var activeWorkouts: [TrainerWorkout] {
        guard let plan else { return [] }
        if let endedOn = plan.endedOn { return plan.workouts.filter { $0.day <= endedOn } }
        if let date = plan.target.date, currentDay > date { return plan.workouts.filter { $0.day <= date } }
        return plan.workouts
    }

    func todayRow(for day: Day) -> TrainerDayRow? {
        guard isActive else { return nil }
        guard let workout = plan?.workouts.first(where: { $0.id == day.iso }) else { return nil }
        let today = currentDay
        return row(workout, outcome: TrainerEngine.dayOutcome(workout, plan: nil, history: history, today: today), context: rowContext(day: today))
    }

    var showsCycleBanner: Bool {
        guard let review = cycleReview else { return false }
        guard let seen = seenCycleEnd else { return true }
        return review.last > seen
    }

    var cycleEnded: Bool {
        guard let plan else { return false }
        if plan.endedOn != nil { return true }
        guard let date = plan.target.date else { return false }
        return currentDay > date || cycleReview != nil
    }

    var finishedWeekCount: Int {
        let now = currentDay
        return plan?.weeks.filter { $0.start.adding(days: TrainerConstants.weekdayCount) <= now }.count ?? 0
    }

    func endCycle() async {
        guard var current = plan, current.endedOn == nil else { return }
        isWorking = true
        defer { isWorking = false }
        current.endedOn = currentDay
        persist(current)
        cycleHistory = await loadCycleHistory()
    }

    func markCycleSeen() {
        guard let review = cycleReview else { return }
        seenCycleEnd = review.last
        store.markCycleSeen(review.last)
    }

    var extraDay: TrainerExtraDay? {
        guard let plan, let review = cycleReview, keptDaysCycleEnd != review.last else { return nil }
        return TrainerEngine.extraDay(
            preference: plan.dayPreference, structure: plan.structure, weekMeters: review.suggestedPeakMeters, paces: plan.paces, target: plan.target
        )
    }

    func keepDays() {
        guard let review = cycleReview else { return }
        keptDaysCycleEnd = review.last
        store.markDaysKept(review.last)
    }

    func suggestedVolumes() -> (start: Int, peak: Int)? {
        guard let review = cycleReview else { return nil }
        return Self.kilometers(start: review.suggestedStartMeters, peak: review.suggestedPeakMeters)
    }

    func cycleVolumes() -> (start: Int, peak: Int)? {
        guard let review = cycleReview else { return nil }
        return Self.kilometers(start: review.currentStartMeters, peak: review.currentPeakMeters)
    }

    private static func kilometers(start: Double, peak: Double) -> (start: Int, peak: Int) {
        (
            Int((start / TrainerConstants.metersPerKilometer).rounded()),
            Int((peak / TrainerConstants.metersPerKilometer).rounded())
        )
    }

    var hasUnseenVersion: Bool {
        guard let number = latestVersion?.number else { return false }
        return number > 1 && number > seenVersion
    }

    var changedDays: Set<Day> {
        Set((latestVersion?.changes ?? []).filter { $0.kind != .unchanged }.compactMap(\.day))
    }

    var changedWeeks: Set<Int> {
        Set((latestVersion?.changes ?? []).filter { $0.kind != .unchanged }.compactMap(\.weekIndex))
    }

    var weekGroups: [TrainerWeekGroup] { weekSnapshot.groups }

    var weekLayout: TrainerWeekLayout { weekSnapshot.layout }

    var scoreboards: [TrainerScoreboard] { weekSnapshot.scoreboards }

    private var weekSnapshot: TrainerWeekSnapshot {
        let key = TrainerWeekSnapshotKey(revision: weekRevision, day: currentDay, weekStart: .current, claude: claudeStore.storedData())
        if let cache = weekCache, cache.key == key { return cache.value }
        let value = makeWeekSnapshot(day: key.day)
        weekCache = (key, value)
        return value
    }

    private func makeWeekSnapshot(day: Day) -> TrainerWeekSnapshot {
        guard let plan else { return TrainerWeekSnapshot() }
        let context = rowContext(day: day)
        let outcomes = TrainerEngine.dayOutcomes(plan: plan, history: history, today: day)
        var rows: [String: TrainerDayRow] = [:]
        for workout in plan.workouts where rows[workout.id] == nil {
            let outcome = outcomes[workout.id] ?? TrainerEngine.dayOutcome(workout, plan: plan, history: history, today: day)
            rows[workout.id] = row(workout, outcome: outcome, context: context)
        }
        let groups = weekGroups(plan: plan, rowsById: rows, day: day)
        return TrainerWeekSnapshot(
            rows: rows, groups: groups, layout: Self.weekLayout(groups, day: day),
            scoreboards: TrainerEngine.scoreboards(plan: plan, history: history, today: day)
        )
    }

    private func weekGroups(plan: TrainerPlan, rowsById: [String: TrainerDayRow], day now: Day) -> [TrainerWeekGroup] {
        let grouped = Dictionary(grouping: plan.workouts.sorted { $0.day < $1.day }) { $0.day.weekStart }
        let planned = plan.plannedMetersByWeek()
        return grouped.keys.sorted().map { start in
            let week = plan.week(displayedFrom: start)
            let meters = week == nil ? nil : planned[start]
            let rows = (grouped[start] ?? []).compactMap { rowsById[$0.id] }
            return TrainerWeekGroup(
                start: start,
                title: TrainerText.weekTitle(index: week?.index, start: start),
                caption: TrainerText.weekCaption(plannedMeters: meters),
                rows: rows,
                plannedKilometers: meters.map { $0 / WorkoutConstants.metersPerKilometer },
                isCurrent: start == now.weekStart,
                isPast: start < now.weekStart,
                isClosed: TrainerEngine.isWeekClosed(rows.map { ($0.workout.kind, $0.status) })
            )
        }
    }

    private static func weekLayout(_ groups: [TrainerWeekGroup], day: Day) -> TrainerWeekLayout {
        let closed = Set(groups.filter(\.isClosed).map(\.start))
        guard let focus = TrainerEngine.focusWeek(starts: groups.map(\.start), current: day.weekStart, closed: closed) else {
            return TrainerWeekLayout()
        }
        return TrainerWeekLayout(
            focus: groups.first { $0.start == focus },
            upcoming: groups.filter { $0.start > focus },
            past: groups.filter { $0.start < focus }.reversed()
        )
    }

    var compareWeeks: [TrainerComparisonWeek] {
        guard let plan else { return [] }
        let now = currentDay
        let first = now.isoWeekStart.adding(days: -TrainerConstants.weekdayCount)
        return (0...TrainerConstants.externalWeeksAhead)
            .map { first.adding(days: $0 * TrainerConstants.weekdayCount) }
            .filter { start in externalWorkouts.contains { $0.day.isoWeekStart == start } }
            .map { TrainerEngine.compare(plan: plan, external: externalWorkouts, history: history, week: $0, today: now) }
    }

    func loadExternal(client: GarminAccountClient?) async {
        guard let client else {
            externalWorkouts = []
            return
        }
        let first = currentDay.weekStart.adding(days: -TrainerConstants.weekdayCount)
        let last = first.adding(days: (TrainerConstants.externalWeeksAhead + 1) * TrainerConstants.weekdayCount - 1)
        guard let workouts = try? await PlannedWorkouts.fetch(client: client, from: first, through: last, ignoring: TrainerSendStore().settings().ignoredProviders), !Task.isCancelled else { return }
        externalWorkouts = workouts.compactMap(TrainerExternalMapper.convert)
    }

    var weekCells: [TrainerWeekCell] {
        guard let plan else { return [] }
        let now = currentDay
        var cells = plan.weeks.map { week in
            TrainerWeekCell(
                id: week.index,
                title: "S\(week.index) · \(week.start.day)/\(week.start.month)",
                kilometers: "\(TrainerText.kilometersNumber(week.plannedMeters)) km",
                detail: Self.isLight(week.start, in: plan)
                    ? TrainerText.lightCell
                    : week.isRecovery
                    ? "\(TrainerText.recoveryWeek) \(TrainerText.kilometersNumber(week.longMeters))"
                    : "\(TrainerText.longRun) \(TrainerText.kilometersNumber(week.longMeters))",
                phase: week.phase,
                isCurrent: week.start <= now && now < week.start.adding(days: TrainerConstants.weekdayCount),
                isPast: week.start.adding(days: TrainerConstants.weekdayCount) <= now,
                isChanged: changedWeeks.contains(week.index),
                isRace: false,
                start: week.start,
                isLight: Self.isLight(week.start, in: plan)
            )
        }
        if plan.target.kind == .race, let date = plan.target.date {
            cells.append(TrainerWeekCell(
                id: Int.max,
                title: "\(date.day)/\(date.month)",
                kilometers: TrainerText.kilometersNumber(plan.target.distanceMeters ?? 0),
                detail: TrainerText.raceCell,
                phase: nil,
                isCurrent: false,
                isPast: false,
                isChanged: false,
                isRace: true
            ))
        }
        return cells
    }

    var weeksToTarget: Int? {
        guard let date = plan?.target.date else { return nil }
        let days = currentDay.days(until: date)
        return days > 0 ? (days + TrainerConstants.weekdayCount - 1) / TrainerConstants.weekdayCount : nil
    }

    var currentWeekIndex: Int? {
        let now = currentDay
        return plan?.weeks.first { $0.start <= now && now < $0.start.adding(days: TrainerConstants.weekdayCount) }?.index
    }

    func row(for iso: String) -> TrainerDayRow? {
        weekSnapshot.rows[iso]
    }

    func weekIndex(of day: Day) -> Int? {
        plan?.week(displayedFrom: day.weekStart)?.index
    }

    func raceOptions() -> [TrainerRaceOption] {
        let now = currentDay
        let races = (try? container.mainContext.fetch(FetchDescriptor<RaceRecord>(predicate: #Predicate { $0.deletedAt == nil }))) ?? []
        return races.compactMap { race in
            guard let day = Day(iso: race.day), day >= now else { return nil }
            return TrainerRaceOption(id: race.id, name: race.name, day: day, distance: race.distance, goalSeconds: race.goalSeconds)
        }
        .sorted { $0.day < $1.day }
    }

    func raceOption(id: String) -> TrainerRaceOption? {
        let races = (try? container.mainContext.fetch(FetchDescriptor<RaceRecord>(predicate: #Predicate { $0.deletedAt == nil }))) ?? []
        guard let race = races.first(where: { $0.id.uuidString == id }), let day = Day(iso: race.day) else { return nil }
        return TrainerRaceOption(id: race.id, name: race.name, day: day, distance: race.distance, goalSeconds: race.goalSeconds)
    }

    func previewStrength() -> [TrainerStrengthSession] {
        TrainerEngine.detectStrength(history: history, today: currentDay)
    }

    func saveStrength(_ sessions: [TrainerStrengthSession]) async {
        let trainer = sessions.filter { $0.source == .trainer }
        if var current = strengthPlan {
            guard current.sessions != trainer else { return await applyStrength(sessions) }
            current.sessions = trainer
            return await saveStrengthPlan(current, mfit: sessions.filter { $0.source == .mfit })
        }
        if !trainer.isEmpty, var created = StrengthPlanMigration.migrate(sessions: trainer, runningPlanEnd: runningPlanEndForStrength, today: currentDay) {
            created.migrated = false
            try? strengthPlanStore.save(created)
            strengthPlan = strengthPlanStore.current()
        }
        await applyStrength(sessions)
    }

    func saveStrengthPlan(_ updated: StrengthPlan) async {
        await saveStrengthPlan(updated, mfit: legacyStrengthSessions.filter { $0.source == .mfit })
    }

    private func saveStrengthPlan(_ edited: StrengthPlan, mfit: [TrainerStrengthSession]) async {
        var updated = edited
        if let previous = strengthPlanStore.current() ?? strengthPlan {
            let left = previous.id == updated.id
                ? Self.leftWeekdays(from: previous.sessions, to: updated.sessions)
                : Set(previous.sessions.map(\.weekday))
            claudeStore.removePlanWeekdays(left, planId: previous.id)
            if previous.id == updated.id {
                let moved = previous.end != updated.end || previous.lastSessionDay() != updated.lastSessionDay()
                updated.endedNotifiedAt = moved ? nil : previous.endedNotifiedAt ?? updated.endedNotifiedAt
            }
        }
        try? strengthPlanStore.save(updated)
        strengthPlan = strengthPlanStore.current()
        await applyStrength(mfit + updated.sessions.filter { $0.source == .trainer })
        await checkStrengthPlanEnd()
    }

    func endStrengthPlan() async {
        if let previous = strengthPlanStore.current() ?? strengthPlan {
            claudeStore.removePlanWeekdays(previous.weekdays, planId: previous.id)
        }
        try? strengthPlanStore.clear()
        strengthPlan = strengthPlanStore.current()
        await applyStrength(legacyStrengthSessions.filter { $0.source == .mfit })
        await checkStrengthPlanEnd()
    }

    var showsStrengthMigrationNotice: Bool {
        guard let strengthPlan, strengthPlan.migrated else { return false }
        return dismissedMigrationPlanId != strengthPlan.id.uuidString
    }

    func dismissStrengthMigrationNotice() {
        guard let strengthPlan else { return }
        dismissedMigrationPlanId = strengthPlan.id.uuidString
        defaults.set(dismissedMigrationPlanId, forKey: StrengthPlanUIConstants.migrationDismissedKey)
    }

    private static func leftWeekdays(from old: [TrainerStrengthSession], to new: [TrainerStrengthSession]) -> Set<Int> {
        let after = Set(new.filter { $0.source == .trainer }.map(\.weekday))
        return Set(old.filter { $0.source == .trainer }.map(\.weekday)).subtracting(after)
    }

    private var runningPlanEndForStrength: Day? {
        plan.flatMap { $0.endedOn == nil ? Self.runningPlanEnd($0) : nil }
    }

    private func applyStrength(_ sessions: [TrainerStrengthSession], announces: Bool = true) async {
        guard var current = plan else {
            standaloneStrength = sessions.sorted { $0.weekday < $1.weekday }
            TrainerStrengthStandaloneStore().save(standaloneStrength)
            return
        }
        isWorking = true
        defer { isWorking = false }
        history = await loadHistory()
        current.strength = sessions
        let adjusted = TrainerEngine.adjust(current, history: history, today: currentDay, now: .now, trigger: .strengthChanged)
        persist(adjusted)
        if announces { recordPlanChange(from: current, kind: .manualEdit) }
        store.markStrengthMigrated()
        markSeen()
    }

    func syncStrength(_ sessions: [TrainerStrengthSession]) async {
        let current = strengthSessions
        guard !sessions.isEmpty, !StrengthSessions.sameMFIT(sessions, current) else { return }
        let trainer = strengthPlan?.sessions.filter { $0.source == .trainer } ?? legacyStrengthSessions.filter { $0.source == .trainer }
        await applyStrength(StrengthSessions.merge(mfit: sessions, into: []) + trainer, announces: false)
    }

    func legSwapSuggestion(kept: Set<String>) -> TrainerLegSwap? {
        guard let plan else { return nil }
        return TrainerLegSwapFinder.find(plan: plan, today: currentDay, kept: kept)
    }

    func applyLegSwap(_ swap: TrainerLegSwap) {
        guard let plan else { return }
        persist(TrainerLegSwapFinder.apply(swap, to: plan, now: .now))
        recordPlanChange(from: plan, kind: .eve)
        markSeen()
    }

    func previewWeeklyMeters() -> Double {
        normalVolume().meters
    }

    func normalVolume() -> TrainerNormalVolume {
        TrainerEngine.normalWeeklyMeters(history: history, today: currentDay, plan: plan)
    }

    func volumeSuggestion(structure: [Int: TrainerDayKind], paces: TrainerPaces, target: TrainerTarget) -> TrainerVolumeSuggestion {
        TrainerEngine.volumeSuggestion(
            history: history, today: currentDay, plan: plan, review: cycleReview, structure: structure, paces: paces, target: target
        )
    }

    func previewPeakMeters(start: Double) -> Double {
        TrainerEngine.defaultPeak(from: start)
    }

    func previewWeeksToPeak(start: Double, peak: Double) -> Int {
        TrainerEngine.weeksToPeak(startMeters: start, peakMeters: peak)
    }

    var easyPaceBand: PaceBand? {
        TrainerEngine.easyPaceBand(plan: plan, history: history, today: currentDay)
    }

    func timeEstimate(_ workout: TrainerWorkout, run: TrainerRun?) -> RunTimeRange? {
        guard run == nil, workout.day >= currentDay else { return nil }
        return TrainerEngine.timeEstimate(workout, fallback: easyPaceBand)
    }

    func previewPaces() -> TrainerPaces {
        TrainerEngine.paces(history: history, today: currentDay)
    }

    func reloadStrengthPlan() {
        let latest = strengthPlanStore.current()
        if latest != strengthPlan { strengthPlan = latest }
    }

    func reloadRemoteStrengthPlan() async {
        reloadStrengthPlan()
        await checkStrengthPlanEnd()
    }

    func reloadFromStore() {
        let stamp = store.updatedAt()
        guard stamp != loadedStamp else { return }
        loadedStamp = stamp
        let before = plan
        plan = store.load()
        strengthPlan = strengthPlanStore.current()
        seenVersion = store.seenVersion
        if isLoaded, let after = plan {
            if after.versions.first?.createdAt != before?.versions.first?.createdAt {
                recordPlanChange(from: before, kind: .newPlan)
            } else if (after.versions.last?.number ?? 0) > (before?.versions.last?.number ?? 0) {
                recordPlanChange(from: before)
            }
        }
        fillMissingWeeks()
        retitleWorkouts()
    }

    func load() async {
        plan = store.load()
        standaloneStrength = TrainerStrengthStandaloneStore().load()
        loadedStamp = store.updatedAt()
        history = await loadHistory()
        if plan != nil { cycleHistory = await loadCycleHistory() }
        isLoaded = true
        fillMissingWeeks()
        retitleWorkouts()
        migrateStrength()
        migrateStrengthPlan()
        await dropOutAndBack()
        let before = plan
        let created = applyPending()
        await notifySignals(created)
        if !created.isEmpty {
            recordPlanChange(from: before)
            await notifyChanges(from: before, versions: created)
        }
        await checkStrengthPlanEnd()
        await refreshNotices(force: true)
    }

    private func dropOutAndBack() async {
        guard let current = plan, current.outAndBack, let volumes = editVolumes(),
              let edit = makeEdit(
                  target: current.target,
                  startMeters: Double(volumes.start) * TrainerConstants.metersPerKilometer,
                  peakMeters: Double(volumes.peak) * TrainerConstants.metersPerKilometer,
                  structure: current.structure, longMode: current.longMode, paceOverrides: current.paceOverrides,
                  dayPreference: current.dayPreference, outAndBack: false
              ) else { return }
        await saveEdit(edit, announces: false)
    }

    func scheduleAutoAdjust() {
        autoTask?.cancel()
        isAdjusting = true
        autoTask = Task { [weak self] in
            await self?.autoAdjust()
            self?.isAdjusting = false
        }
    }

    func cancelAutoAdjust() {
        autoTask?.cancel()
        autoTask = nil
        isAdjusting = false
        resumeSettling()
    }

    func settleAutoAdjust() async {
        while !Task.isCancelled, let task = autoTask {
            await withCheckedContinuation { continuation in
                settleWaiters.append(continuation)
                Task { @MainActor [weak self] in
                    await task.value
                    if self?.autoTask == task { self?.autoTask = nil }
                    self?.resumeSettling()
                }
            }
        }
    }

    private func resumeSettling() {
        let waiters = settleWaiters
        settleWaiters = []
        waiters.forEach { $0.resume() }
    }

    @discardableResult
    func autoAdjust() async -> [TrainerVersion] {
        reloadFromStore()
        guard plan != nil else {
            await refreshNotices(force: true)
            return []
        }
        let loaded = await loadHistory()
        guard !Task.isCancelled else { return [] }
        history = loaded
        let cycle = await loadCycleHistory()
        guard !Task.isCancelled else { return [] }
        cycleHistory = cycle
        reloadFromStore()
        guard !Task.isCancelled else { return [] }
        let before = plan
        let created = applyPending()
        await notifySignals(created)
        if !created.isEmpty {
            recordPlanChange(from: before)
            await notifyChanges(from: before, versions: created)
        }
        await checkStrengthPlanEnd()
        await refreshNotices(force: true)
        return created
    }

    func closeWeek(_ start: Day) async -> TrainerVersion? {
        reloadFromStore()
        guard let current = plan, current.endedOn == nil, let week = current.week(displayedFrom: start) else { return nil }
        if let closed = current.versions.last(where: { $0.trigger == .weekEnded(week.index) }) { return closed }
        let loaded = await loadHistory()
        guard !Task.isCancelled, plan == current else { return nil }
        history = loaded
        persist(TrainerEngine.adjust(current, history: history, today: currentDay, now: .now, trigger: .weekEnded(week.index)))
        guard let created = plan?.versions.last, created.trigger == .weekEnded(week.index) else { return nil }
        recordPlanChange(from: current)
        await notifySignals([created])
        await notifyChanges(from: current, versions: [created])
        return created
    }

    func isLightWeek(_ start: Day) -> Bool { plan.map { Self.isLight(start, in: $0) } == true }

    private static func isLight(_ start: Day, in plan: TrainerPlan) -> Bool {
        plan.lightWeeks.contains(start) || plan.earlyLightWeeks[start] != nil
    }

    func toggleLightWeek(_ start: Day) async {
        guard let plan else { return }
        isWorking = true
        defer { isWorking = false }
        history = await loadHistory()
        persist(TrainerEngine.adjust(plan, history: history, today: currentDay, now: .now, trigger: .lightWeek(start)))
        recordPlanChange(from: plan, kind: .adjustPlan)
        markSeen()
    }

    var longSuggestion: TrainerLongSuggestion? {
        TrainerEngine.longModeSuggestion(history: history, plan: plan, today: currentDay)
    }

    func setLongMode(_ mode: TrainerLongMode) async {
        guard let current = plan, current.longMode != mode else { return }
        isWorking = true
        defer { isWorking = false }
        history = await loadHistory()
        persist(TrainerEngine.adjust(current, history: history, today: currentDay, now: .now, trigger: .longModeChanged))
        recordPlanChange(from: current, kind: .manualEdit)
        markSeen()
    }

    func forecast(for day: Day) async -> [HourlyWeather] {
        guard day >= currentDay, currentDay.days(until: day) <= PlannedExtrasConstants.forecastDaysAhead,
              let coordinate = PlannedWeather.lastRunStart(context: container.mainContext) else { return [] }
        return await PlannedWeather.forecast(day: day, coordinate: coordinate)
    }

    func previewLightWeekStarts() -> [Day] {
        let first = currentDay.isoWeekStart
        return (0..<TrainerConstants.lightWeekChoices).map { first.adding(days: $0 * TrainerConstants.weekdayCount) }
    }

    func createPlan(
        target: TrainerTarget, structure: [Int: TrainerDayKind], strength: [TrainerStrengthSession], startMeters: Double?,
        peakMeters: Double?, lightWeeks: [Day] = [], longMode: TrainerLongMode = .continuous, dayPreference: TrainerDayPreference? = nil,
        paceOverrides: [TrainerPaceKind: Double] = [:], outAndBack: Bool = false
    ) async {
        isWorking = true
        defer { isWorking = false }
        history = await loadHistory()
        if plan != nil { cycleHistory = await loadCycleHistory() }
        let previous = plan
        let review = cycleReview
        let form = strength.isEmpty ? standaloneStrength : strength
        let trainer = strengthPlanStore.current().map { $0.sessions.filter { $0.source == .trainer } } ?? form.filter { $0.source == .trainer }
        let created = TrainerEngine.create(
            target: target, structure: structure, strength: form.filter { $0.source == .mfit } + trainer, history: history, today: currentDay, now: .now,
            startMeters: startMeters, peakMeters: peakMeters, lightWeeks: lightWeeks, longMode: longMode, dayPreference: dayPreference,
            paceOverrides: paceOverrides, outAndBack: outAndBack
        )
        archiveCycle(previous, review: review, afterPeakMeters: TrainerEngine.volumes(of: created, history: history, today: currentDay).peak)
        persist(created)
        recordPlanChange(from: previous, kind: .newPlan)
        cycleHistory = history
        store.markStrengthMigrated()
        markSeen()
        await createStrengthPlanIfMissing(trainer)
    }

    private func createStrengthPlanIfMissing(_ trainer: [TrainerStrengthSession]) async {
        guard strengthPlanStore.current() == nil, !trainer.isEmpty,
              var created = StrengthPlanMigration.migrate(sessions: trainer, runningPlanEnd: runningPlanEndForStrength, today: currentDay) else { return }
        created.migrated = false
        try? strengthPlanStore.save(created)
        strengthPlan = strengthPlanStore.current()
        await checkStrengthPlanEnd()
    }

    @discardableResult
    func request(_ request: TrainerRequest) async -> TrainerVersion? {
        guard let plan else { return nil }
        isWorking = true
        defer { isWorking = false }
        history = await loadHistory()
        let adjusted = TrainerEngine.adjust(plan, history: history, today: currentDay, now: .now, trigger: .request(request))
        persist(adjusted)
        recordPlanChange(from: plan, kind: .adjustPlan)
        markSeen()
        let created = adjusted.versions.filter { $0.number > plan.versions.last?.number ?? 0 }
        await notifyChanges(from: plan, versions: created)
        return adjusted.versions.last
    }

    func previewAdjust(_ trigger: TrainerTrigger) async -> (before: TrainerPlan, after: TrainerPlan)? {
        guard let plan else { return nil }
        isWorking = true
        defer { isWorking = false }
        history = await loadHistory()
        return (plan, TrainerEngine.adjust(plan, history: history, today: currentDay, now: .now, trigger: trigger))
    }

    func editVolumes() -> (start: Int, peak: Int)? {
        guard let plan else { return nil }
        let volumes = TrainerEngine.volumes(of: plan, history: history, today: currentDay)
        return (
            Int((volumes.start / TrainerConstants.metersPerKilometer).rounded()),
            Int((volumes.peak / TrainerConstants.metersPerKilometer).rounded())
        )
    }

    func makeEdit(
        target: TrainerTarget, startMeters: Double, peakMeters: Double, structure: [Int: TrainerDayKind], longMode: TrainerLongMode,
        paceOverrides: [TrainerPaceKind: Double], dayPreference: TrainerDayPreference? = nil, outAndBack: Bool? = nil
    ) -> TrainerEdit? {
        guard let plan else { return nil }
        return TrainerEngine.makeEdit(
            for: plan, target: target, startMeters: startMeters, peakMeters: peakMeters, structure: structure, strength: plan.strength,
            longMode: longMode, paceOverrides: paceOverrides, history: history, today: currentDay, dayPreference: dayPreference,
            outAndBack: outAndBack
        )
    }

    func previewEdit(_ edit: TrainerEdit) -> [TrainerChange] {
        guard let plan else { return [] }
        return TrainerEngine.previewEdit(plan, edit: edit, history: history, today: currentDay, now: .now)
    }

    func saveEdit(_ edit: TrainerEdit, announces: Bool = true) async {
        guard let current = plan else { return }
        isWorking = true
        defer { isWorking = false }
        history = await loadHistory()
        persist(TrainerEngine.adjust(current, history: history, today: currentDay, now: .now, trigger: .edited(edit)))
        if announces { recordPlanChange(from: current, kind: .manualEdit) }
        markSeen()
    }

    func saveDays(preference: TrainerDayPreference, structure: [Int: TrainerDayKind]) async {
        guard let current = plan else { return }
        isWorking = true
        defer { isWorking = false }
        history = await loadHistory()
        let next = TrainerEngine.changeDays(current, preference: preference, structure: structure, history: history, today: currentDay, now: .now)
        guard next != current else { return }
        persist(next)
        recordPlanChange(from: current, kind: .manualEdit)
        markSeen()
    }

    func publishLastRun(closed: Day) -> WeeklyPublishLastRun {
        WeeklyPublishRule.lastRun(plan: plan?.endedOn == nil ? plan : nil, closed: closed)
    }

    func canEdit(_ row: TrainerDayRow) -> Bool {
        (row.status == .planned || row.status == .today) && row.workout.day >= currentDay && TrainerEngine.isEditable(row.workout)
    }

    func swapCandidates(for day: Day) -> [Day] {
        guard let plan else { return [] }
        let now = currentDay
        return plan.workouts
            .filter { $0.day.isoWeekStart == day.isoWeekStart && $0.day != day && $0.day >= now && $0.kind != .race }
            .filter { workout in !history.runs.contains { $0.day == workout.day } }
            .map(\.day)
            .sorted()
    }

    func saveWorkoutEdit(day: Day, edited: TrainerWorkout?, swapWith other: Day?, kind: PlanChangeKind = .manualEdit) {
        guard var current = plan else { return }
        let before = current
        if let edited { current = TrainerEngine.editWorkout(current, edited, now: .now) }
        if let other { current = TrainerEngine.swapWorkouts(current, day, other, now: .now) }
        guard current != plan else { return }
        persist(current)
        recordPlanChange(from: before, kind: kind)
        markSeen()
    }

    func saveLongPostpone(_ postpone: TrainerLongPostpone, restore: Bool) {
        guard let current = plan else { return }
        let next = restore ? TrainerEngine.restoreLong(current, postpone, now: .now) : TrainerEngine.postponeLong(current, postpone, now: .now)
        guard next != current else { return }
        persist(next)
        recordPlanChange(from: current, kind: .postponeLong)
        markSeen()
    }

    func reclosableWeek() -> TrainerWeek? {
        guard let plan, let week = TrainerEngine.reclosableWeek(plan, today: currentDay),
              let closure = plan.versions.last(where: { $0.trigger == .weekEnded(week.index) }) else { return nil }
        let closedOn = Day.today(now: closure.createdAt)
        let weekEnd = week.start.adding(days: TrainerAdjustConstants.daysPerWeek)
        return history.runs.contains { $0.day > closedOn && $0.day < weekEnd } ? week : nil
    }

    func recloseProposal() async -> TrainerAdjustProposal? {
        guard let current = plan, let week = reclosableWeek() else { return nil }
        isWorking = true
        defer { isWorking = false }
        history = await loadHistory()
        guard plan == current, let after = TrainerEngine.reclose(current, history: history, today: currentDay, now: .now) else { return nil }
        return TrainerAdjustRouter.proposal(
            action: .reclose(week.index), before: current, after: after, today: currentDay, fallback: TrainerAdjustText.recloseButton, choosesDays: true
        )
    }

    func saveReclose(keeping: Set<Day>) async {
        guard let current = plan else { return }
        isWorking = true
        defer { isWorking = false }
        history = await loadHistory()
        guard plan == current, let next = TrainerEngine.reclose(current, history: history, today: currentDay, now: .now, keeping: keeping),
              let created = next.versions.last else { return }
        persist(next)
        recordPlanChange(from: current, kind: .adjustPlan)
        await notifyChanges(from: current, versions: [created])
        markSeen()
    }

    func saveMove(from: Day, to: Day) {
        guard let current = plan else { return }
        let next = TrainerEngine.moveWorkout(current, from: from, to: to, now: .now)
        guard next != current else { return }
        persist(next)
        recordPlanChange(from: current, kind: .adjustPlan)
        markSeen()
    }

    func saveReorder(_ draft: TrainerReorderDraft) async {
        if let current = plan {
            let next = TrainerEngine.reorderWeek(current, draft: draft, now: .now)
            if next != current {
                persist(next)
                recordPlanChange(from: current, kind: .adjustPlan)
                markSeen()
            }
        }
        guard let strengthPlan else { return }
        let updated = strengthPlan.replacingWeekMoves(draft.week, with: draft.strengthEntries)
        guard updated != strengthPlan else { return }
        await saveStrengthPlan(updated)
    }

    func saveUndoMove(_ move: TrainerWorkoutMove) {
        guard let current = plan else { return }
        let next = TrainerEngine.undoMove(current, move, now: .now)
        guard next != current else { return }
        persist(next)
        recordPlanChange(from: current, kind: .adjustPlan)
        markSeen()
    }

    func setCourseLibrary(_ library: CourseLibrary) {
        courseLibrary = library
    }

    func setCourseChoice(_ choice: CourseChoice?, on day: Day) {
        guard var next = plan else { return }
        next.courseOverrides[day] = choice
        guard next != plan else { return }
        persist(next)
    }

    func revertWorkout(_ day: Day) async {
        guard let current = plan else { return }
        isWorking = true
        defer { isWorking = false }
        history = await loadHistory()
        persist(TrainerEngine.revertWorkout(current, day: day, history: history, today: currentDay, now: .now))
        recordPlanChange(from: current, kind: .manualEdit)
        markSeen()
    }

    func deletePlan() {
        do {
            try store.delete()
            plan = nil
            seenVersion = 0
            loadedStamp = store.updatedAt()
            onChange()
            scheduleNoticeRefresh()
        } catch {
            saveFailed = true
        }
    }

    func markSeen() {
        guard let number = latestVersion?.number else { return }
        seenVersion = number
        store.markSeen(number)
    }

    func resolvedCategory(shortcut: TrainerRequestCategory?, text: String) -> TrainerRequestCategory {
        shortcut ?? TrainerEngine.classify(requestText: text)
    }

    private func archiveCycle(_ previous: TrainerPlan?, review: TrainerCycleReview?, afterPeakMeters: Double) {
        guard let previous, let review, !review.weeks.isEmpty else { return }
        store.archive(TrainerCycleSummary(
            title: TrainerText.targetTitle(previous.target), first: review.first, last: review.last, verdict: review.verdict,
            beforePeakMeters: review.currentPeakMeters, afterPeakMeters: afterPeakMeters, resultSeconds: review.raceSeconds
        ))
        cycleSummaries = store.cycleSummaries()
    }

    private func fillMissingWeeks() {
        guard let current = plan, current.endedOn == nil,
              let filled = TrainerEngine.fillMissingWeeks(current, history: history, today: currentDay) else { return }
        persist(filled)
    }

    func migrateStrengthPlan() {
        _ = try? strengthPlanStore.migrateIfNeeded(sessions: legacyStrengthSessions, runningPlanEnd: runningPlanEndForStrength, today: currentDay)
        strengthPlan = strengthPlanStore.current()
    }

    private static func runningPlanEnd(_ plan: TrainerPlan) -> Day? {
        plan.target.date ?? plan.weeks.last.map { $0.start.adding(days: 6) }
    }

    private func migrateStrength() {
        guard var current = plan, current.endedOn == nil, current.strength.isEmpty, !store.strengthMigrated else { return }
        let detected = TrainerEngine.detectStrength(history: history, today: currentDay)
        guard !detected.isEmpty else { return }
        current.strength = detected
        persist(TrainerEngine.adjust(current, history: history, today: currentDay, now: .now, trigger: .strengthChanged))
        store.markStrengthMigrated()
    }

    private func applyPending() -> [TrainerVersion] {
        guard var current = plan, current.endedOn == nil else { return [] }
        let refreshed = TrainerEngine.refreshingRules(current, history: history, today: currentDay, now: .now)
        let triggers = TrainerEngine.pendingTriggers(refreshed ?? current, history: history, today: currentDay)
        guard refreshed != nil || !triggers.isEmpty else { return [] }
        let previous = current.versions.last?.number ?? 0
        if let refreshed { current = refreshed }
        for trigger in triggers {
            current = TrainerEngine.adjust(current, history: history, today: currentDay, now: .now, trigger: trigger)
        }
        persist(current)
        return current.versions.filter { $0.number > previous }
    }

    private func notifySignals(_ created: [TrainerVersion]) async {
        guard !created.isEmpty, let plan else { return }
        await signalNotifier.notify(created, plan: plan)
    }

    func checkLongHeat() async {
        let tomorrow = currentDay.adding(days: 1)
        guard isActive, let workout = plan?.workouts.first(where: { $0.day == tomorrow }), workout.kind == .long else {
            await heatNotifier.update(longDay: tomorrow, heat: nil)
            return
        }
        guard heatNotifier.deliveryDate != nil else { return }
        let weather = await forecast(for: tomorrow)
        guard !Task.isCancelled else { return }
        let recent = TodayModel.recentRuns(context: container.mainContext)
        let noon = Calendar.current.date(from: DateComponents(year: tomorrow.year, month: tomorrow.month, day: tomorrow.day, hour: 12)) ?? .now
        let usual = UsualHour.hour(for: noon, long: true, runs: UsualHourText.usualRuns(recent), now: .now, calendar: .current)
        let heat = TrainerHeatDayBuilder.make(
            weather: weather, longPace: plan?.paces.long, usualHour: usual, hotSessions: ActivityRecord.hotSessions(before: .now, among: recent)
        )
        await heatNotifier.update(longDay: tomorrow, heat: heat)
    }

    func scheduleNoticeRefresh() {
        noticeTask?.cancel()
        noticeTask = Task { [weak self] in
            guard !Task.isCancelled else { return }
            await self?.refreshNotices()
        }
    }

    func settleNotices() async {
        await noticeTask?.value
    }

    func refreshNotices(force: Bool = false) async {
        let tomorrow = currentDay.adding(days: 1)
        let workouts = isActive ? plan?.workouts ?? [] : []
        let tomorrowWorkout = workouts.first { $0.day == tomorrow }
        if force || heatChecked?.day != tomorrow || heatChecked?.workout != tomorrowWorkout {
            await checkLongHeat()
            if !Task.isCancelled { heatChecked = (tomorrow, tomorrowWorkout) }
        }
        await checkWatchPending()
        await refreshChangeWatch()
    }

    private func notifyChanges(from before: TrainerPlan?, versions: [TrainerVersion]) async {
        guard let before, let after = plan, after.endedOn == nil else { return }
        let done = Set(history.runs.map(\.day))
        await changeNotifier.notify(before: before.workouts, after: after.workouts, today: currentDay, done: done, watch: watchState)
        changeNotifier.recordLaterChanges(versions, plan: after, today: currentDay)
    }

    func refreshChangeWatch() async {
        await changeNotifier.refresh(isActive ? plan?.workouts ?? [] : [], today: currentDay, watch: watchState)
    }

    private func watchState(_ workout: TrainerWorkout) -> TrainerChangeWatch {
        guard sendsToGarmin else { return .none }
        let store = TrainerSendStore(defaults: defaults)
        let settings = store.settings()
        guard settings.runFromTrainer, let item = runSendItem(workout) else { return .none }
        if TrainerSendBuilder.status(item, records: store.records()) == .current { return .current }
        return settings.auto?.kinds.contains(.run) == true ? .none : .pending
    }

    private func retitleWorkouts() {
        guard let current = plan else { return }
        let renamed = TrainerEngine.retitled(current, from: currentDay)
        if renamed.workouts != current.workouts { persist(renamed) }
    }

    private func persist(_ next: TrainerPlan) {
        plan = next
        do {
            try store.save(next)
            loadedStamp = store.updatedAt()
            saveFailed = false
            onChange()
            scheduleNoticeRefresh()
        } catch {
            saveFailed = true
        }
    }

    private func loadCycleHistory() async -> TrainerHistory {
        await loadHistory(since: plan?.weeks.map(\.start).min())
    }

    private func loadHistory(since: Day? = nil) async -> TrainerHistory {
        let container = container
        let day = currentDay
        return await historyCache.history(for: TrainerHistoryKey(day: day, since: since, weekStart: .current)) {
            await Task.detached(priority: .utility) {
                TrainerHistoryLoader.load(container: container, today: day, since: since)
            }.value
        }
    }

    static func dayOutcome(
        _ workout: TrainerWorkout, plan: TrainerPlan?, history: TrainerHistory, today: Day
    ) -> (status: TrainerDayStatus, run: TrainerRun?, hosted: TrainerWorkout?) {
        let outcome = TrainerEngine.dayOutcome(workout, plan: plan, history: history, today: today)
        return (outcome.status, outcome.run, outcome.hosted)
    }

    private func rowContext(day: Day) -> TrainerRowContext {
        TrainerRowContext(
            today: day,
            nextLongDay: plan?.workouts.filter { $0.kind == .long && $0.day >= day }.map(\.day).min(),
            paceBand: TrainerEngine.easyPaceBand(plan: plan, history: history, today: day),
            changedDays: changedDays
        )
    }

    private func row(_ workout: TrainerWorkout, outcome result: TrainerDayOutcome, context: TrainerRowContext) -> TrainerDayRow {
        var lines = plan.map { plan in
            TrainerEngine.strengthStatus(day: workout.day, plan: plan, history: history).map {
                TrainerStrengthLine(id: $0.session.id, name: $0.session.name, isDone: $0.done != nil, source: $0.session.source)
            }
        } ?? []
        let freeClaude = isFreeClaudeDay(workout.day)
        lines = lines.filter { $0.source == .mfit || isStrengthPlanActive(on: workout.day) }.map { line in
            var copy = line
            copy.isClaude = freeClaude && line.source == .trainer
            return copy
        }
        if let override = claudeOverride(on: workout.day) {
            let done = history.strength.contains { $0.day == workout.day && $0.counts }
            lines = [TrainerStrengthLine(id: override.id, name: override.name, isDone: done, source: .trainer, isClaude: true)]
        }
        return TrainerDayRow(
            workout: workout, status: result.status, run: result.run, isChanged: context.changedDays.contains(workout.day), strength: lines,
            longStage: workout.day == context.nextLongDay ? plan?.longStage : nil,
            estimate: result.run == nil && workout.day >= context.today ? TrainerEngine.timeEstimate(workout, fallback: context.paceBand) : nil,
            postponed: postponeRole(workout.day), hosted: result.hosted
        )
    }

    private func postponeRole(_ day: Day) -> TrainerLongPostponeRole? {
        if let move = plan.flatMap({ TrainerEngine.move($0, involving: day) }) {
            return day == move.from ? .movedFrom(move) : .movedTo(move)
        }
        guard let postpone = plan.flatMap({ TrainerEngine.longPostpone($0, week: day) }) else { return nil }
        if day == postpone.from { return .freed(postpone) }
        if day == postpone.to { return .moved(postpone) }
        return nil
    }
}
