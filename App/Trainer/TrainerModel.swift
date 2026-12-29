import Foundation
import GarminAPI
import Insights
import Metrics
import Observation
import Storage
import SwiftData
import LoopCore

@MainActor @Observable final class TrainerModel {
    private(set) var plan: TrainerPlan? {
        didSet {
            reviewCache = nil
            weekRevision &+= 1
        }
    }
    private(set) var history = TrainerHistory(runs: []) {
        didSet {
            weekRevision &+= 1
            hasHistory = true
        }
    }
    @ObservationIgnored private(set) var hasHistory = false
    private(set) var cycleHistory = TrainerHistory(runs: []) {
        didSet {
            reviewCache = nil
            weekRevision &+= 1
        }
    }
    private(set) var seenVersion: Int
    private(set) var keptMissedDays: Set<Day>
    private(set) var keptDoneSwapDays: Set<Day>
    private(set) var isLoaded = false
    private(set) var isWorking = false
    var isSendingToGarmin = false {
        didSet { if isSendingToGarmin != oldValue { garminSends.sendingChanged() } }
    }
    private(set) var successPulse = 0
    private(set) var failurePulse = 0
    private(set) var isAdjusting = false
    private(set) var saveFailed = false
    private(set) var externalWorkouts: [TrainerExternalWorkout] = []
    @ObservationIgnored private(set) var externalLoaded = false
    @ObservationIgnored var orphanFailures: [Int64: Date] = [:]
    private(set) var standaloneStrength: [TrainerStrengthSession] = []
    private(set) var strengthPlan: StrengthPlan? { didSet { weekRevision &+= 1 } }
    private(set) var weekRevision = 0

    func strengthChanged() { weekRevision &+= 1 }
    private(set) var dismissedMigrationPlanId: String?
    private(set) var seenCycleEnd: Day?
    private(set) var keptDaysCycleEnd: Day?
    private(set) var cycleSummaries: [TrainerCycleSummary]
    private(set) var courseLibrary: CourseLibrary

    @ObservationIgnored let container: ModelContainer
    @ObservationIgnored var weekStrengthCache: (key: TrainerWeekStrengthKey, value: [Day: DSWeekStrength])?
    @ObservationIgnored var courseResolutions: [Day: CourseResolution] = [:]
    @ObservationIgnored var planZonesCache: (key: PlanZonesKey, value: PlanZones)?
    @ObservationIgnored var zoneTrendCache: (key: TrainerZoneTrendKey, value: TrainerZoneTrend)?
    @ObservationIgnored private let store: TrainerStore
    @ObservationIgnored private let today: @Sendable () -> Day
    var mfitPauses: MFITPauses
    var publishedWeek: Day?
    @ObservationIgnored let defaults: UserDefaults
    @ObservationIgnored private let signalNotifier: TrainerSignalNotifier
    @ObservationIgnored private let changeNotifier: TrainerChangeNotifier
    @ObservationIgnored let watchPendingNotifier: WatchPendingNotifier
    @ObservationIgnored var hasGarminAccount: @MainActor () -> Bool = { false }
    @ObservationIgnored private(set) var finishedPlanBadges: [PlanBadgeEarned] = []
    @ObservationIgnored var historyReady: @MainActor () -> Bool = { true }
    @ObservationIgnored var lastActivitySync: @MainActor () -> Date? = { .now }
    @ObservationIgnored var pullRemote: @MainActor () async -> Bool = { true }
    @ObservationIgnored private var remoteUnreachable = false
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
    @ObservationIgnored private var shownPlanCache: (key: TrainerShownPlanKey, plan: TrainerPlan?)?
    @ObservationIgnored private var weekCache: (key: TrainerWeekSnapshotKey, value: TrainerWeekSnapshot)?
    @ObservationIgnored private let historyCache = TrainerHistoryCache()
    @ObservationIgnored private var noticeTask: Task<Void, Never>?
    @ObservationIgnored var onChange: @MainActor () -> Void = {}
    @ObservationIgnored var onPlanChangeEmail: @MainActor () -> Void = {}
    @ObservationIgnored let planChangeEmails: PlanChangeEmailStore?
    let garminSends: GarminSendCoordinator

    init(
        container: ModelContainer, store: TrainerStore = TrainerStore(), today: @escaping @Sendable () -> Day = { Day.today() },
        defaults: UserDefaults = AccountScope.current.defaults, signalNotifier: TrainerSignalNotifier? = nil,
        changeNotifier: TrainerChangeNotifier? = nil,
        watchPendingNotifier: WatchPendingNotifier = WatchPendingNotifier(),
        strengthPlanStore: StrengthPlanStore = StrengthPlanStore(), courseLibraryStore: CourseLibraryStore = CourseLibraryStore(),
        claudeStore: ClaudeStrengthStore = ClaudeStrengthStore(),
        planEndScheduler: any NotificationScheduling = NoticeInboxScheduler.standard,
        canNotifyPlanEnd: Bool = StrengthPlanEndNotifier.runsOnPhone, planChangeEmails: PlanChangeEmailStore?? = nil,
        garminSends: GarminSendCoordinator? = nil
    ) {
        self.planChangeEmails = planChangeEmails ?? PlanChangeEmailStore(defaults: defaults)
        self.garminSends = garminSends ?? GarminSendCoordinator()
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
        self.mfitPauses = MFITPauseStore(defaults: defaults).load()
        self.publishedWeek = WeeklyPublishStore(defaults: defaults).publishedWeek()
        self.signalNotifier = signalNotifier ?? TrainerSignalNotifier(defaults: defaults)
        self.changeNotifier = changeNotifier ?? TrainerChangeNotifier(defaults: defaults)
        self.watchPendingNotifier = watchPendingNotifier
        self.dismissedMigrationPlanId = defaults.string(forKey: StrengthPlanUIConstants.migrationDismissedKey)
        self.seenVersion = store.seenVersion
        self.keptMissedDays = Set((defaults.stringArray(forKey: TrainerConstants.keptMissedDefaultsKey) ?? []).compactMap { Day(iso: $0) })
        self.keptDoneSwapDays = Set((defaults.stringArray(forKey: TrainerConstants.keptDoneSwapDefaultsKey) ?? []).compactMap { Day(iso: $0) })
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
        guard let plan = shownPlan else { return [] }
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
        if let cycle = plan.cycle { return !cycle.continuous && plan.lastDay.map { currentDay > $0 } ?? false }
        guard let date = plan.target.date else { return false }
        return currentDay > date || cycleReview != nil
    }

    var finishedWeekCount: Int {
        let now = currentDay
        return plan?.ownWeeks.filter { $0.start.adding(days: TrainerConstants.weekdayCount) <= now }.count ?? 0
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

    var weekGroups: [TrainerWeekGroup] { weekSnapshot.groups }

    var weekLayout: TrainerWeekLayout { weekSnapshot.layout }

    var splitWeek: Day? {
        plan == nil || cycleEnded ? nil : weekLayout.focus?.start
    }

    var scoreboards: [TrainerScoreboard] { weekSnapshot.scoreboards }

    var shownPlan: TrainerPlan? {
        let key = TrainerShownPlanKey(revision: weekRevision, day: currentDay)
        if let cache = shownPlanCache, cache.key == key { return cache.plan }
        let shown = plan.map { TrainerEngine.showingMissedWorkouts($0, history: planHistory, today: key.day) }
        shownPlanCache = (key, shown)
        return shown
    }

    private var weekSnapshot: TrainerWeekSnapshot {
        let key = TrainerWeekSnapshotKey(revision: weekRevision, day: currentDay, weekStart: .current, published: publishedWeek, claude: claudeStore.storedData())
        if let cache = weekCache, cache.key == key { return cache.value }
        let value = makeWeekSnapshot(day: key.day)
        weekCache = (key, value)
        return value
    }

    private var planHistory: TrainerHistory {
        guard let first = plan?.weeks.map(\.start).min(), first < currentDay.adding(days: -TrainerConstants.historyDays) else { return history }
        return history.completed(with: cycleHistory)
    }

    private func makeWeekSnapshot(day: Day) -> TrainerWeekSnapshot {
        guard let plan = shownPlan else { return TrainerWeekSnapshot() }
        let context = rowContext(day: day)
        let history = planHistory
        let outcomes = TrainerEngine.dayOutcomes(plan: plan, history: history, today: day)
        var rows: [String: TrainerDayRow] = [:]
        for workout in plan.workouts where rows[workout.id] == nil {
            let outcome = outcomes[workout.id] ?? TrainerEngine.dayOutcome(workout, plan: plan, history: history, today: day)
            rows[workout.id] = row(workout, outcome: outcome, context: context)
        }
        let start = visibleWindow.weekStart
        let groups = weekGroups(plan: plan, rowsById: rows, day: day).filter { !hasActivePlan || $0.start <= start }
        return TrainerWeekSnapshot(
            rows: rows, groups: groups, layout: Self.weekLayout(groups, week: hasActivePlan ? start : day.weekStart),
            scoreboards: TrainerEngine.scoreboards(plan: plan, history: history, today: visibleReferenceDay)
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
                title: TrainerText.weekTitle(index: week?.number, start: start),
                caption: TrainerText.weekCaption(plannedMeters: meters),
                rows: rows,
                plannedKilometers: meters.map { $0 / WorkoutConstants.metersPerKilometer },
                isCurrent: start == now.weekStart,
                isPast: start < now.weekStart,
                isClosed: TrainerEngine.isWeekClosed(rows.map { ($0.workout.kind, $0.status) })
            )
        }
    }

    private static func weekLayout(_ groups: [TrainerWeekGroup], week: Day) -> TrainerWeekLayout {
        guard let focus = TrainerEngine.focusWeek(starts: groups.map(\.start), current: week) else {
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
            externalLoaded = false
            return
        }
        let first = currentDay.weekStart.adding(days: -TrainerConstants.weekdayCount)
        let last = first.adding(days: (TrainerConstants.externalWeeksAhead + 1) * TrainerConstants.weekdayCount - 1)
        guard let workouts = try? await PlannedWorkouts.fetch(client: client, from: first, through: last, ignoring: TrainerSendStore().settings().ignoredProviders), !Task.isCancelled else { return }
        externalWorkouts = workouts.compactMap(TrainerExternalMapper.convert)
        externalLoaded = true
    }

    func loadSendHistory() async {
        guard !hasHistory else { return }
        history = await loadHistory()
    }

    var weekCells: [TrainerWeekCell] {
        guard let plan = shownPlan else { return [] }
        let now = visibleReferenceDay
        var cells = plan.weeks.filter { $0.index > 0 || ($0.index == 0 && $0.number == nil) }.map { week in
            TrainerWeekCell(
                id: week.index,
                title: TrainerText.weekCellTitle(week),
                kilometers: "\(TrainerText.kilometersNumber(week.plannedMeters)) km",
                detail: Self.isLight(week.start, in: plan)
                    ? TrainerText.lightCell
                    : week.isRecovery
                    ? "\(TrainerText.recoveryWeek) \(TrainerText.kilometersNumber(week.longMeters))"
                    : "\(TrainerText.longRun) \(TrainerText.kilometersNumber(week.longMeters))",
                phase: week.phase,
                isCurrent: week.start <= now && now < week.start.adding(days: TrainerConstants.weekdayCount),
                isPast: week.start.adding(days: TrainerConstants.weekdayCount) <= now,
                isRace: false,
                start: week.start,
                isLight: Self.isLight(week.start, in: plan),
                number: week.number,
                phaseTitle: TrainerText.phaseName(of: week)
            )
        }
        if plan.target.kind == .race, let date = plan.target.date {
            cells.append(TrainerWeekCell(
                id: Int.max,
                title: date.dayMonth,
                kilometers: TrainerText.kilometersNumber(plan.target.distanceMeters ?? 0),
                detail: TrainerText.raceCell,
                phase: nil,
                isCurrent: false,
                isPast: false,
                isRace: true
            ))
        }
        return cells
    }

    var weeksToTarget: Int? {
        plan?.target.date.flatMap { Self.weeksToTarget($0, today: currentDay) }
    }

    nonisolated static func weeksToTarget(_ date: Day, today: Day) -> Int? {
        switch today.days(until: date) {
        case ...0: nil
        case 1: 1
        default: today.calendarWeeks(until: date)
        }
    }

    var currentWeek: TrainerWeek? { plan?.week(covering: currentDay) }

    func row(for iso: String) -> TrainerDayRow? {
        weekSnapshot.rows[iso]
    }

    func weekNumber(of day: Day) -> Int? {
        plan?.week(displayedFrom: day.weekStart)?.number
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

    func saveStrength(_ edited: [TrainerStrengthSession]) async {
        let sessions = keepingPausedMFIT(edited)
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

    private func keepingPausedMFIT(_ sessions: [TrainerStrengthSession]) -> [TrainerStrengthSession] {
        guard isMFITPaused else { return sessions }
        return sessions.filter { $0.source != .mfit } + storedMFITSessions
    }

    func saveStrengthPlan(_ updated: StrengthPlan) async {
        await saveStrengthPlan(updated, mfit: storedMFITSessions)
    }

    private func saveStrengthPlan(_ edited: StrengthPlan, mfit: [TrainerStrengthSession]) async {
        var updated = edited
        if let previous = strengthPlanStore.current() ?? strengthPlan {
            let left = previous.id == updated.id
                ? Self.leftWeekdays(from: previous.sessions, to: updated.sessions)
                : Set(previous.sessions.map(\.weekday))
            claudeStore.removePlanWeekdays(left, planId: previous.id)
            if previous.id == updated.id {
                let moved = previous.end != updated.end || previous.lastSessionDay(raceDay: runRaceDay) != updated.lastSessionDay(raceDay: runRaceDay)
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
        await applyStrength(storedMFITSessions)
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
        guard historyReady(), !sessions.isEmpty, !StrengthSessions.sameMFIT(sessions, storedMFITSessions) else { return }
        let trainer = strengthPlan?.sessions.filter { $0.source == .trainer } ?? legacyStrengthSessions.filter { $0.source == .trainer }
        await applyStrength(StrengthSessions.merge(mfit: sessions, into: []) + trainer, announces: false)
    }

    func legSwapSuggestion(kept: Set<String>) -> TrainerLegSwap? {
        guard let plan else { return nil }
        return TrainerLegSwapFinder.find(plan: plan, today: currentDay, kept: kept, heavyLegsName: heavyLegsName(), isVisible: isVisible)
    }

    func applyLegSwap(_ swap: TrainerLegSwap) {
        guard let plan else { return }
        persist(TrainerLegSwapFinder.apply(swap, to: plan, now: .now))
        recordPlanChange(from: plan, kind: .eve)
        markSeen()
    }

    func previewWeeklyMeters() -> Double {
        normalVolume().startMeters
    }

    func normalVolume() -> TrainerNormalVolume {
        TrainerEngine.normalWeeklyMeters(history: history, today: currentDay, plan: plan)
    }

    func volumeSuggestion(structure: [Int: TrainerDayKind], paces: TrainerPaces, target: TrainerTarget, start: Day) -> TrainerVolumeSuggestion {
        TrainerEngine.volumeSuggestion(
            history: history, today: currentDay, plan: plan, review: cycleReview, structure: structure, paces: paces, target: target, start: start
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

    func pulse(success: Bool) {
        if success { successPulse += 1 } else { failurePulse += 1 }
    }

    func reason(for workout: TrainerWorkout) -> TrainerReason? {
        TrainerEngine.reason(for: workout, manualPaces: Set((plan?.paceOverrides ?? [:]).keys))
    }

    func timeEstimate(_ workout: TrainerWorkout) -> RunTimeRange? {
        TrainerEngine.timeEstimate(workout, fallback: easyPaceBand)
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
        plan = store.load()
        strengthPlan = strengthPlanStore.current()
        seenVersion = store.seenVersion
        fillMissingWeeks()
        retitleWorkouts()
        keepWeekOriginal()
    }

    func load() async {
        plan = store.load()
        standaloneStrength = TrainerStrengthStandaloneStore().load()
        loadedStamp = store.updatedAt()
        history = await loadHistory()
        if plan != nil { cycleHistory = await loadCycleHistory() }
        isLoaded = true
        await syncBeforeRewriting()
        if plan != nil { cycleHistory = await loadCycleHistory() }
        fillMissingWeeks()
        retitleWorkouts()
        keepWeekOriginal()
        migrateStrength()
        migrateStrengthPlan()
        await dropHeatLeftovers()
        await dropOutAndBack()
        let before = plan
        let created = applyPending()
        await notifySignals(created)
        if !created.isEmpty {
            recordPlanChange(from: before)
            await notifyChanges(from: before, versions: created)
        }
        await checkStrengthPlanEnd()
        await refreshNotices()
    }

    private func syncBeforeRewriting() async {
        remoteUnreachable = !(await pullRemote())
        reloadFromStore()
        guard !remoteUnreachable, store.publishLocalRewrite() else { return }
        loadedStamp = store.updatedAt()
        onChange()
    }

    private func dropHeatLeftovers() async {
        defaults.removeObject(forKey: TrainerConstants.removedIncludedHeatDefaultsKey)
        for id in await planEndScheduler.pending() where id.hasPrefix(TrainerConstants.removedLongHeatNoticePrefix) {
            await planEndScheduler.cancel(id: id)
        }
    }

    private func dropOutAndBack() async {
        guard historyReady(), !remoteUnreachable, let current = plan, current.outAndBack, let volumes = editVolumes(),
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
        await syncBeforeRewriting()
        guard plan != nil else {
            await refreshNotices()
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
        await refreshNotices()
        return created
    }

    func closingHistory(_ current: TrainerPlan) async -> TrainerHistory? {
        guard historyReady() else { return nil }
        let loaded = await loadHistory()
        let cycle = current.cycle == nil && current.next == nil ? cycleHistory : await loadCycleHistory()
        guard !Task.isCancelled, plan == current else { return nil }
        history = loaded
        cycleHistory = cycle
        return current.cycle == nil ? history : cycleHistory
    }

    func closeWeek(_ start: Day, byHand: Bool = false) async -> TrainerVersion? {
        guard historyReady() else { return nil }
        reloadFromStore()
        guard let current = plan, current.endedOn == nil, let week = current.week(displayedFrom: start) else { return nil }
        if let closed = current.versions.last(where: { $0.trigger == .weekEnded(week.index) }) { return closed }
        guard let source = await closingHistory(current) else { return nil }
        let previous = current.versions.last?.number ?? 0
        persist(startingNextIfDue(TrainerEngine.adjust(
            current, history: source, today: currentDay, now: .now, trigger: .weekEnded(week.index), endsByHand: byHand
        )), automatic: !byHand)
        guard let created = plan?.versions.last(where: { $0.number > previous && $0.trigger.closesWeek }) else { return nil }
        recordPlanChange(from: current, kind: current.next != nil && plan?.next == nil ? .newPlan : nil)
        await notifySignals([created])
        await notifyChanges(from: current, versions: [created])
        return created
    }

    func rewritePlan(kind: PlanChangeKind, change: (TrainerPlan) -> TrainerPlan) async {
        isWorking = true
        defer { isWorking = false }
        cycleHistory = await loadCycleHistory()
        history = await loadHistory()
        guard let current = plan else { return }
        let next = change(current)
        guard next != current else { return }
        persist(next)
        recordPlanChange(from: current, kind: kind)
        pulse(success: !saveFailed)
        markSeen()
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

    func previewLightWeekStarts(from start: Day) -> [Day] {
        let first = start.isoWeekStart
        return (0..<TrainerConstants.lightWeekChoices).map { first.adding(days: $0 * TrainerConstants.weekdayCount) }
    }

    func createPlan(
        target: TrainerTarget, structure: [Int: TrainerDayKind], strength: [TrainerStrengthSession], startMeters: Double?,
        peakMeters: Double?, lightWeeks: [Day] = [], longMode: TrainerLongMode = .continuous, dayPreference: TrainerDayPreference? = nil,
        paceOverrides: [TrainerPaceKind: Double] = [:], outAndBack: Bool = false, start: Day? = nil, hills: Bool = true
    ) async {
        isWorking = true
        defer { isWorking = false }
        history = await loadHistory()
        if plan != nil { cycleHistory = await loadCycleHistory() }
        let previous = plan
        let review = cycleReview
        let form = keepingPausedMFIT(strength.isEmpty ? standaloneStrength : strength)
        let trainer = strengthPlanStore.current().map { $0.sessions.filter { $0.source == .trainer } } ?? form.filter { $0.source == .trainer }
        let created = TrainerEngine.create(
            target: target, structure: structure, strength: form.filter { $0.source == .mfit } + trainer, history: history, today: currentDay, now: .now,
            startMeters: startMeters, peakMeters: peakMeters, lightWeeks: lightWeeks, longMode: longMode, dayPreference: dayPreference,
            paceOverrides: paceOverrides, outAndBack: outAndBack, start: start, hills: hills
        )
        archiveCycle(previous, review: review, replacement: created, on: max(start ?? currentDay, currentDay))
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
        pulse(success: !saveFailed)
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
        paceOverrides: [TrainerPaceKind: Double], dayPreference: TrainerDayPreference? = nil, outAndBack: Bool? = nil,
        hills: Bool? = nil
    ) -> TrainerEdit? {
        guard let plan else { return nil }
        return TrainerEngine.makeEdit(
            for: plan, target: target, startMeters: startMeters, peakMeters: peakMeters, structure: structure, strength: plan.strength,
            longMode: longMode, paceOverrides: paceOverrides, history: history, today: currentDay, dayPreference: dayPreference,
            outAndBack: outAndBack, hills: hills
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
        let edited = TrainerEngine.adjust(current, history: history, today: currentDay, now: .now, trigger: .edited(edit))
        archiveDroppedCycles(from: current, to: edited)
        persist(edited)
        if announces {
            recordPlanChange(from: current, kind: .manualEdit)
            pulse(success: !saveFailed)
        }
        markSeen()
    }

    func saveDays(preference: TrainerDayPreference, structure: [Int: TrainerDayKind], longerEasyRuns: Bool) async {
        guard let current = plan else { return }
        isWorking = true
        defer { isWorking = false }
        history = await loadHistory()
        let next = TrainerEngine.changeDays(
            current, preference: preference, structure: structure, longerEasyRuns: longerEasyRuns, history: history, today: currentDay, now: .now
        )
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
            .filter { $0.day.isoWeekStart == day.isoWeekStart && $0.day != day && $0.day >= now && $0.kind != .race && isVisible($0.day) }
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
        pulse(success: !saveFailed)
        markSeen()
    }

    func saveLongPostpone(_ postpone: TrainerLongPostpone, restore: Bool) {
        guard let current = plan else { return }
        let next = restore ? TrainerEngine.restoreLong(current, postpone, now: .now) : TrainerEngine.postponeLong(current, postpone, now: .now)
        guard next != current else { return }
        persist(next)
        recordPlanChange(from: current, kind: .postponeLong)
        pulse(success: !saveFailed)
        markSeen()
    }

    func reclosableWeek() -> TrainerWeek? {
        guard let plan, let week = TrainerEngine.reclosableWeek(plan, today: currentDay),
              TrainerEngine.hasRunsAfterClosing(plan, week: week, history: history) else { return nil }
        return week
    }

    func recloseProposal() async -> TrainerAdjustProposal? {
        guard let current = plan, let week = reclosableWeek() else { return nil }
        isWorking = true
        defer { isWorking = false }
        history = await loadHistory()
        guard plan == current, let after = TrainerEngine.reclose(current, history: history, today: currentDay, now: .now) else { return nil }
        return TrainerAdjustRouter.proposal(
            action: .reclose(week.index), before: current, after: after, today: currentDay, fallback: TrainerAdjustText.recloseButton, choosesDays: true,
            isVisible: isVisible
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
        pulse(success: !saveFailed)
        await notifyChanges(from: current, versions: [created])
        markSeen()
    }

    func saveMove(from: Day, to: Day) {
        guard let current = plan else { return }
        let next = TrainerEngine.moveWorkout(current, from: from, to: to, now: .now)
        guard next != current else { return }
        persist(next)
        recordPlanChange(from: current, kind: .adjustPlan)
        pulse(success: !saveFailed)
        markSeen()
    }

    func keepMissedDays(_ days: [Day]) {
        guard !days.isEmpty else { return }
        let oldest = currentDay.adding(days: -TrainerConstants.weekdayCount)
        keptMissedDays = keptMissedDays.filter { $0 >= oldest }.union(days)
        defaults.set(keptMissedDays.map(\.iso).sorted(), forKey: TrainerConstants.keptMissedDefaultsKey)
    }

    func keepDoneSwapDays(_ days: [Day]) {
        guard !days.isEmpty else { return }
        let oldest = currentDay.adding(days: -TrainerConstants.weekdayCount)
        keptDoneSwapDays = keptDoneSwapDays.filter { $0 >= oldest }.union(days)
        defaults.set(keptDoneSwapDays.map(\.iso).sorted(), forKey: TrainerConstants.keptDoneSwapDefaultsKey)
    }

    func saveReorder(_ draft: TrainerReorderDraft) async {
        if draft.doneChoices.isEmpty { keepMissedDays(missedWorkoutDays(in: draft)) }
        keepDoneSwapDays(Array(draft.doneChoices.keys))
        if let current = plan {
            let next = TrainerEngine.reorderWeek(current, draft: draft, now: .now)
            if next != current {
                persist(next)
                recordPlanChange(from: current, kind: .adjustPlan)
                pulse(success: !saveFailed)
                markSeen()
            }
        }
        guard let strengthPlan else { return }
        let updated = strengthPlan.replacingWeekMoves(draft.week, with: draft.strengthEntries)
        guard updated != strengthPlan else { return }
        await saveStrengthPlan(updated)
    }

    func savePlacedMissed(_ draft: TrainerReorderDraft) {
        guard let current = plan else { return }
        var next = TrainerEngine.reorderWeek(current, draft: draft, now: .now)
        guard next != current else { return }
        let kept = Set(next.workouts.filter { current.workouts.contains($0) }.map(\.day))
        next.movedWorkouts += current.movedWorkouts.filter { move in
            move.from.isoWeekStart == draft.week && kept.contains(move.from) && kept.contains(move.to)
        }
        persist(next)
        recordPlanChange(from: current, kind: .adjustPlan)
        pulse(success: !saveFailed)
        markSeen()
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
        courseResolutions = [:]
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

    func archiveCycle(_ previous: TrainerPlan?, review: TrainerCycleReview?, replacement: TrainerPlan, on start: Day) {
        guard let previous else { return }
        let peak = TrainerEngine.volumes(of: replacement, history: history, today: currentDay).peak
        TrainerCycleArchiver.summaries(
            previous, review: review, replacement: replacement, afterPeakMeters: peak, history: history, start: start
        ).forEach(store.archive)
        cycleSummaries = store.cycleSummaries()
    }

    private func archiveDroppedCycles(from previous: TrainerPlan, to edited: TrainerPlan) {
        guard edited.cycleRecords.isEmpty, !previous.cycleRecords.isEmpty else { return }
        TrainerCycleArchiver.finished(previous, afterPeakMeters: previous.peakMeters ?? 0).forEach(store.archive)
        cycleSummaries = store.cycleSummaries()
    }

    private func fillMissingWeeks() {
        guard let current = plan, current.endedOn == nil,
              let filled = TrainerEngine.fillMissingWeeks(current, history: history, today: currentDay) else { return }
        persist(filled, automatic: true)
    }

    func migrateStrengthPlan() {
        _ = try? strengthPlanStore.migrateIfNeeded(sessions: legacyStrengthSessions, runningPlanEnd: runningPlanEndForStrength, today: currentDay)
        strengthPlan = strengthPlanStore.current()
    }

    private static func runningPlanEnd(_ plan: TrainerPlan) -> Day? {
        plan.target.date ?? plan.lastDay
    }

    private func migrateStrength() {
        guard historyReady(), !remoteUnreachable, var current = plan, current.endedOn == nil, current.strength.isEmpty, !store.strengthMigrated else { return }
        let detected = TrainerEngine.detectStrength(history: history, today: currentDay)
        guard !detected.isEmpty else { return }
        current.strength = detected
        persist(TrainerEngine.adjust(current, history: history, today: currentDay, now: .now, trigger: .strengthChanged))
        store.markStrengthMigrated()
    }

    func recordFinishedPlan(_ badge: PlanBadgeEarned) {
        let store = GamificationStore(defaults: defaults)
        guard !store.badges().contains(where: { $0.block == badge.block && $0.id == badge.id }) else { return }
        store.addBadges([badge])
        finishedPlanBadges.append(badge)
    }

    func takeFinishedPlanBadges() -> [PlanBadgeEarned] {
        defer { finishedPlanBadges = [] }
        return finishedPlanBadges
    }

    private func applyPending() -> [TrainerVersion] {
        guard historyReady(), var current = plan else { return [] }
        let previous = current.versions.last?.number ?? 0
        let started = startingNextIfDue(current)
        let promoted = started != current
        current = started
        guard current.endedOn == nil else { return [] }
        let refreshed = TrainerEngine.refreshingRules(current, history: history, today: currentDay, now: .now)
        var triggers = TrainerEngine.pendingTriggers(refreshed ?? current, history: history, today: currentDay)
        guard promoted || refreshed != nil || !triggers.isEmpty else { return [] }
        if let refreshed { current = refreshed }
        while !triggers.isEmpty {
            let trigger = triggers.removeFirst()
            let cycle = current.cycleNumber
            let source = current.cycle != nil && trigger.closesWeek ? cycleHistory : history
            current = TrainerEngine.adjust(current, history: source, today: currentDay, now: .now, trigger: trigger)
            if current.cycleNumber != cycle {
                triggers = TrainerEngine.pendingTriggers(current, history: history, today: currentDay)
            }
        }
        persist(startingNextIfDue(current), automatic: true)
        return current.versions.filter { $0.number > previous }
    }

    private func notifySignals(_ created: [TrainerVersion]) async {
        guard !created.isEmpty, let plan else { return }
        await signalNotifier.notify(created, plan: plan)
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

    func refreshNotices() async {
        await checkWatchPending()
        await refreshChangeWatch()
    }

    private func notifyChanges(from before: TrainerPlan?, versions: [TrainerVersion]) async {
        guard let before, let after = plan, after.endedOn == nil else { return }
        let done = Set(history.runs.map(\.day))
        await changeNotifier.notify(before: before.workouts, after: visibleWorkouts, today: currentDay, done: done, watch: watchState)
        changeNotifier.recordLaterChanges(versions.map(visibleVersion), plan: after, today: currentDay)
    }

    func refreshChangeWatch() async {
        await changeNotifier.refresh(isActive ? visibleWorkouts : [], today: currentDay, watch: watchState)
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
        if renamed.workouts != current.workouts { persist(renamed, automatic: true) }
    }

    private func keepWeekOriginal() {
        guard isLoaded, historyReady(), let current = plan, current.endedOn == nil else { return }
        let kept = TrainerEngine.keepingWeekOriginal(current, history: history, today: currentDay)
        if kept.weekOriginals != current.weekOriginals { persist(kept, automatic: true) }
    }

    func persist(_ next: TrainerPlan, automatic: Bool = false) {
        plan = next
        do {
            if automatic, remoteUnreachable { try store.saveLocalRewrite(next) } else { try store.save(next) }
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
            TrainerEngine.strengthStatus(day: workout.day, plan: plan, history: history) { session in
                session.source == .mfit ? !mfitPauses.covers(workout.day) : isStrengthPlanActive(on: workout.day)
            }.map {
                TrainerStrengthLine(id: $0.session.id, name: $0.session.name, isDone: $0.done != nil, source: $0.session.source, activityId: $0.done?.activityId)
            }
        } ?? []
        let freeClaude = isFreeClaudeDay(workout.day)
        lines = lines.map { line in
            var copy = line
            copy.isClaude = freeClaude && line.source == .trainer
            return copy
        }
        if let override = claudeOverride(on: workout.day) {
            let done = history.strength.first { $0.day == workout.day && $0.counts }
            lines = [TrainerStrengthLine(id: override.id, name: override.name, isDone: done != nil, source: .trainer, isClaude: true, activityId: done?.activityId)]
        }
        return TrainerDayRow(
            workout: workout, status: result.status, run: result.run, isChanged: context.changedDays.contains(workout.day), strength: lines,
            longStage: workout.day == context.nextLongDay ? plan?.longStage : nil,
            estimate: result.run == nil ? TrainerEngine.timeEstimate(workout, fallback: context.paceBand) : nil,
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
