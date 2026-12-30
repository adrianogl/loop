import Insights
import SwiftUI
import LoopCore
import WorkoutAnalysis

struct TrainerNewPlanView: View {
    var isEditing = false
    var suggestedVolumes: (start: Int, peak: Int)? = nil
    var suggestedDays: TrainerDayPreference? = nil
    var initialRaceId: UUID? = nil
    @Environment(AppModel.self) private var app
    @Environment(\.dsCloseModal) private var closeModal
    @State private var mode = TrainerTargetMode.race
    @State private var form = TrainerCycleForm()
    @State private var startChoice: TrainerStartChoice?
    @State private var startDate = Date.now
    @State private var review: TrainerPlanReview?
    @State private var raceId: UUID?
    @State private var hasDeadline = false
    @State private var deadline = Date.now.addingTimeInterval(TrainerConstants.defaultDeadlineSeconds)
    @State private var structure = TrainerEngine.defaultStructure
    @State private var dayPreference = TrainerDayPreference.standard
    @State private var strength: [TrainerStrengthSession] = []
    @State private var strengthLoaded = false
    @State private var startKilometers: Int?
    @State private var peakKilometers: Int?
    @State private var goalPace = TrainerConstants.goalPaceDefault
    @State private var goalKilometers = TrainerConstants.goalDistanceDefault
    @State private var lightWeeks: Set<Day> = []
    @State private var longMode = TrainerLongMode.continuous
    @State private var hills = true
    @State private var longerEasyRuns = false
    @State private var weeklyMeters: [Day: Double] = [:]
    @State private var profile: TrainerPlanProfile?
    @State private var paceOverrides: [TrainerPaceKind: Double] = [:]
    @State private var preview: [TrainerChange] = []
    @State private var prefilled = false
    @State private var runsBeforeComeback: Int?
    @State private var continuedForm: TrainerCycleForm?

    private var model: TrainerModel { app.trainer }

    var body: some View {
        let ranges = planningRanges
        let shortfall = startShortfall(ranges)
        return DSModalStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    section(TrainerText.goalLabel, first: true)
                    DSSegmentBar(options: TrainerConstants.targetModeOptions, selection: $mode, neutral: true)
                    targetCard
                    if mode == .focus {
                        section(TrainerCyclePlanText.cycleSection)
                        TrainerCycleLengthCard(form: $form, minimumWeeks: minimumWeeks)
                    }
                    if !isEditing {
                        section(TrainerCyclePlanText.startSection)
                        startCard
                    }
                    section(TrainerText.volumeSection)
                    volumeCard(shortfall)
                    if !isEditing { lightWeeksCard }
                    section(TrainerText.daysSection)
                    daysCards(ranges)
                    section(followsStrengthPlan ? TrainerText.strengthLongSection : TrainerText.longModeTitle)
                    TrainerLongModeCard(mode: longMode, suggestion: model.longSuggestion) { longMode = $0 }
                    if followsStrengthPlan { strengthLink }
                    section(TrainerHillsText.section)
                    TrainerHillsCard(isOn: $hills, focus: mode == .focus ? form.focus : nil)
                    section(TrainerText.pacesSection)
                    if isEditing {
                        TrainerPaceEditCard(
                            history: model.previewPaces(), racePace: target().flatMap { TrainerEngine.racePace($0) },
                            isGoal: mode == .paceDistance, overrides: $paceOverrides
                        )
                        TrainerEditPreviewCard(lines: model.previewLines(preview))
                    } else {
                        if model.previewPaces().easyRuns == 0 {
                            TrainerRecentRaceCard(overrides: $paceOverrides)
                        }
                        pacesCard
                    }
                    if mode == .focus { TrainerFocusSummary(focus: form.focus, weeks: form.weeks).padding(.top, DSSpacing.s4) }
                    if let profile, !isEditing {
                        TrainerPlanProfileCard(profile: profile, focus: mode == .focus ? form.focus : nil).padding(.top, DSSpacing.s4)
                    }
                    if isEditing, startsAfterTarget { TrainerWarningLine(text: TrainerCyclePlanText.raceBeforeStart) }
                    Button { isEditing ? save() : openReview() } label: {
                        HStack(spacing: 8) {
                            if model.isWorking { BrandLoader(size: .mini) }
                            Text(primaryTitle)
                        }
                    }
                    .buttonStyle(.ds(.primary))
                    .disabled(!canCreate(shortfall) || model.isWorking)
                    .padding(.top, DSSpacing.s4)
                }
                .padding(.horizontal, BrandConstants.screenPadding)
                .padding(.top, 8)
                .padding(.bottom, 24)
            }
            .background(BrandBackground())
            .navigationTitle(isEditing ? TrainerText.editPlanTitle : TrainerText.newPlanTitle)
            .navigationBarTitleDisplayMode(.inline)
            .dsModalCancel(TrainerText.cancel)
            .navigationDestination(for: TrainerRoute.self) { _ in TrainerStrengthView() }
            .dsModal(item: $review) { TrainerPlanReviewView(review: $0) }
        }
        .onChange(of: form.focus) { _, focus in changeFocus(focus) }
        .onChange(of: form.weeks) { useCycleSuggestion() }
        .onChange(of: mode) { _, mode in if mode == .focus { useCycleSuggestion() } else if !isEditing { useSuggestion() } }
        .onChange(of: currentEdit) { _, edit in preview = edit.map(model.previewEdit) ?? [] }
        .task(id: profileRequest(shortfall)) {
            guard let request = profileRequest(shortfall) else { return profile = nil }
            try? await Task.sleep(for: TrainerPlanProfileCardConstants.delay)
            guard !Task.isCancelled else { return }
            let next = await model.profile(request)
            guard !Task.isCancelled else { return }
            profile = next
        }
        .task {
            guard !isEditing else { return }
            weeklyMeters = await model.weeklyRunMeters()
        }
        .task {
            await model.load()
            prefill()
            if !isEditing { continueCycle() }
            if let initialRaceId {
                raceId = initialRaceId
                mode = .race
            }
            if !isEditing, startKilometers == nil { applySuggestion() }
            if raceId == nil { raceId = model.raceOptions().first?.id }
            startDate = TrainerStartDates.date(TrainerStartDates.nextMonday(from: model.currentDay))
            if startKilometers == nil { useSuggestion() }
            if !strengthLoaded {
                strengthLoaded = true
                strength = model.strengthPlan == nil ? model.previewStrength() : model.strengthSessions
            }
        }
    }

    private var primaryTitle: String {
        isEditing ? TrainerText.saveEditButton : TrainerCyclePlanText.reviewButton
    }

    private var currentEdit: TrainerEdit? {
        guard isEditing, prefilled, let target = target() else { return nil }
        return model.makeEdit(
            target: target, startMeters: Double(chosenStart) * TrainerConstants.metersPerKilometer,
            peakMeters: Double(chosenPeak) * TrainerConstants.metersPerKilometer, structure: structure, longMode: longMode,
            paceOverrides: paceOverrides, dayPreference: dayPreference, outAndBack: false, hills: hills
        )
    }

    private var planningPaces: TrainerPaces {
        isEditing ? model.plan?.paces ?? model.previewPaces() : model.previewPaces()
    }

    private var planningRanges: [Int: TrainerVolumeRange] {
        volumeRanges(paces: planningPaces, target: target() ?? TrainerDaysConstants.fallbackTarget)
    }

    private func daysCards(_ ranges: [Int: TrainerVolumeRange]) -> some View {
        let peak = Double(chosenPeak) * TrainerConstants.metersPerKilometer
        let paces = planningPaces
        let goal = target() ?? TrainerDaysConstants.fallbackTarget
        return TrainerDaysCards(
            preference: Binding(get: { dayPreference }, set: { next in
                dayPreference = next
                structure = TrainerEngine.suggestedStructure(next)
            }),
            structure: $structure, strength: $strength, longerEasyRuns: $longerEasyRuns,
            suggested: TrainerEngine.suggestedStructure(dayPreference),
            meters: TrainerEngine.peakWeekMeters(structure: structure, peakMeters: peak, paces: paces, target: goal),
            peakMeters: peak,
            warnings: TrainerEngine.dayWarnings(structure: structure, strength: model.heavyLegSessions(followsStrengthPlan ? model.strengthSessions : strength), peakMeters: peak, paces: paces, target: goal),
            showsStrength: !followsStrengthPlan,
            volumeRows: volumeRows(ranges),
            suggestedRuns: TrainerEngine.suggestedRuns(ranges: ranges, current: dayPreference.runs, peakMeters: peak)
        )
    }

    private func volumeRanges(paces: TrainerPaces, target: TrainerTarget) -> [Int: TrainerVolumeRange] {
        var ranges: [Int: TrainerVolumeRange] = [:]
        for runs in TrainerDaysPlanner.runsRange(dayPreference) {
            let days = runs == dayPreference.runs ? structure : TrainerEngine.suggestedStructure(TrainerDaysPlanner.settingRuns(dayPreference, runs: runs))
            ranges[runs] = TrainerEngine.volumeRange(structure: days, paces: paces, target: target)
        }
        return ranges
    }

    private func startShortfall(_ ranges: [Int: TrainerVolumeRange]) -> TrainerStartShortfall? {
        guard !(mode == .focus && form.focus == .comeback), !keepsPlanStart else { return nil }
        return TrainerEngine.startShortfall(ranges: ranges, current: dayPreference.runs, startMeters: meters(chosenStart))
    }

    private var keepsPlanStart: Bool {
        guard isEditing, let plan = model.plan, let current = model.editVolumes()?.start else { return false }
        return chosenStart >= current && dayPreference.runs <= plan.dayPreference.runs
    }

    private func volumeRows(_ ranges: [Int: TrainerVolumeRange]) -> [TrainerVolumeRangeRow] {
        let shown = (dayPreference.runs - 1)...(dayPreference.runs + 1)
        return ranges.keys.sorted().filter(shown.contains).compactMap { runs in ranges[runs].map { TrainerVolumeRangeRow(runs: runs, range: $0) } }
    }


    private var followsStrengthPlan: Bool {
        isEditing || model.strengthPlan != nil
    }

    private var strengthLink: some View {
        let sessions = model.strengthSessions
        return NavigationLink(value: TrainerRoute.strength) {
            DSLane(
                title: TrainerText.strengthTitle, value: sessions.isEmpty ? TrainerText.strengthCardEmpty : TrainerText.strengthSummary(sessions),
                style: .text, showsChevron: true
            )
        }
        .buttonStyle(.cardLink)
    }

    private func section(_ title: String, first: Bool = false) -> some View {
        DSSectionTitle(title)
            .padding(.top, first ? 4 : DSSpacing.sectionTop - 10)
            .padding(.bottom, DSSpacing.sectionBottom - 10)
    }

    private func prefill() {
        guard isEditing, !prefilled, let current = model.plan, let volumes = model.editVolumes() else { return }
        prefilled = true
        let target = current.target
        switch target.kind {
        case .race:
            mode = .race
            raceId = target.raceId
        case .text:
            mode = .focus
            form = TrainerCycleForm(target: target, plan: current, today: model.currentDay)
        case .paceDistance:
            mode = .paceDistance
            goalPace = Int((target.goalPace ?? Double(goalPace)).rounded())
            goalKilometers = Int(((target.distanceMeters ?? 0) / TrainerConstants.metersPerKilometer).rounded())
        }
        if let date = target.date, target.kind == .paceDistance {
            hasDeadline = true
            deadline = Calendar.current.date(from: DateComponents(year: date.year, month: date.month, day: date.day)) ?? deadline
        }
        startKilometers = volumes.start
        peakKilometers = volumes.peak
        dayPreference = current.dayPreference
        structure = current.structure
        strength = current.strength
        longMode = current.longMode
        hills = current.hills
        longerEasyRuns = target.allowsLongerEasyRuns
        paceOverrides = current.paceOverrides
        strengthLoaded = true
        applySuggestion()
    }

    private func continueCycle() {
        guard let previous = model.plan, let cycle = previous.cycle, !prefilled else { return }
        prefilled = true
        mode = .focus
        form = TrainerCycleForm(settings: cycle)
        if cycle.focus == .comeback { form.choose(.performance) }
        continuedForm = form
        dayPreference = previous.dayPreference
        structure = previous.structure
        longMode = previous.longMode
        hills = previous.hills
        longerEasyRuns = previous.target.allowsLongerEasyRuns
        paceOverrides = previous.paceOverrides
    }

    private var minimumWeeks: Int {
        guard isEditing, model.plan?.cycle != nil else { return 0 }
        return model.currentWeek?.number ?? 0
    }

    private var runCount: Int { TrainerEngine.runCount(structure) }

    private func meters(_ kilometers: Int) -> Double { Double(kilometers) * TrainerConstants.metersPerKilometer }

    private func changeFocus(_ focus: TrainerFocus) {
        guard !isEditing else { return }
        if focus == .comeback, dayPreference.runs > TrainerCyclePlanConstants.comebackRuns {
            runsBeforeComeback = dayPreference.runs
            setRuns(TrainerCyclePlanConstants.comebackRuns)
        } else if focus != .comeback, let runs = runsBeforeComeback {
            runsBeforeComeback = nil
            setRuns(runs)
        }
        useCycleSuggestion()
    }

    private func setRuns(_ runs: Int) {
        dayPreference = TrainerDaysPlanner.settingRuns(dayPreference, runs: runs)
        structure = TrainerEngine.suggestedStructure(dayPreference)
    }

    private func useCycleSuggestion() {
        guard !isEditing, mode == .focus, let target = target() else { return }
        if suggestedVolumes != nil, form.focus == continuedForm?.focus, form.weeks == continuedForm?.weeks { return applySuggestion() }
        let volumes = model.suggestedCycleVolumes(focus: form.focus, weeks: form.weeks, structure: structure, target: target)
        startKilometers = kilometers(volumes.start)
        peakKilometers = kilometers(volumes.peak)
    }

    private func applySuggestion() {
        if let suggestedDays {
            dayPreference = suggestedDays
            structure = TrainerEngine.suggestedStructure(suggestedDays)
        }
        guard let suggestedVolumes else { return }
        startKilometers = suggestedVolumes.start
        peakKilometers = suggestedVolumes.peak
    }

    private var averageKilometers: Int {
        Int((model.previewWeeklyMeters() / TrainerConstants.metersPerKilometer).rounded())
    }

    private var volumeSuggestion: TrainerVolumeSuggestion {
        let paces = isEditing ? model.plan?.paces ?? model.previewPaces() : model.previewPaces()
        return model.volumeSuggestion(structure: structure, paces: paces, target: target() ?? TrainerDaysConstants.fallbackTarget, start: startDay)
    }

    private func kilometers(_ meters: Double) -> Int {
        Int((meters / TrainerConstants.metersPerKilometer).rounded())
    }

    private func useSuggestion() {
        guard mode != .focus else { return useCycleSuggestion() }
        let suggestion = volumeSuggestion
        startKilometers = kilometers(suggestion.startMeters)
        peakKilometers = kilometers(suggestion.peakMeters)
    }

    private var suggestionBox: some View {
        let suggestion = volumeSuggestion
        let inUse = chosenStart == kilometers(suggestion.startMeters) && chosenPeak == kilometers(suggestion.peakMeters)
        return TrainerVolumeSuggestionBox(suggestion: suggestion, inUse: inUse) { useSuggestion() }
    }


    private var chosenStart: Int { startKilometers ?? averageKilometers }

    private var chosenPeak: Int {
        let peak = max(peakKilometers ?? defaultPeak(for: chosenStart), chosenStart)
        return mode == .focus && !isEditing ? reach(peak) : peak
    }

    private func reach(_ peak: Int) -> Int {
        kilometers(TrainerEngine.cycleReach(start: meters(chosenStart), peak: meters(peak), weeks: form.weeks, runs: runCount))
    }

    private func defaultPeak(for start: Int) -> Int {
        let meters = model.previewPeakMeters(start: Double(start) * TrainerConstants.metersPerKilometer)
        return Int((meters / TrainerConstants.metersPerKilometer).rounded())
    }

    private var datedTarget: Bool {
        mode == .race || hasDeadline
    }

    private func volumeCard(_ shortfall: TrainerStartShortfall?) -> some View {
        let start = chosenStart
        let peak = chosenPeak
        let weeks = model.previewWeeksToPeak(
            start: Double(start) * TrainerConstants.metersPerKilometer, peak: Double(peak) * TrainerConstants.metersPerKilometer
        )
        return VStack(alignment: .leading, spacing: DSSpacing.s2) {
            DSLaneGroup {
                DSStepperLane(
                    title: TrainerText.startTitle, detail: TrainerText.normalAverage(model.normalVolume()), value: TrainerText.weeklyValue(start),
                    canDecrement: start > TrainerConstants.weeklyKilometersRange.lowerBound,
                    canIncrement: start < TrainerConstants.weeklyKilometersRange.upperBound,
                    onDecrement: { startKilometers = start - 1 }, onIncrement: { startKilometers = start + 1 }
                )
                DSStepperLane(
                    title: showsProgression ? TrainerCyclePlanText.cyclePeak : TrainerText.peakTitle, value: TrainerText.weeklyValue(peak),
                    canDecrement: peak > start, canIncrement: canRaisePeak(peak),
                    onDecrement: { peakKilometers = peak - 1 }, onIncrement: { peakKilometers = peak + 1 }
                )
                if showsProgression { TrainerProgressionLanes(form: $form, peakMeters: meters(peak)) }
                if mode != .focus { suggestionBox }
            }
            if let shortfall { TrainerWarningLine(text: TrainerDaysText.startShortfall(shortfall, runs: dayPreference.runs)) }
            if showsProgression {
                TrainerProgressionPeaks(
                    form: form, startMeters: meters(start), peakMeters: meters(peak), structure: structure, paces: model.plan?.paces ?? model.previewPaces(),
                    target: target() ?? TrainerDaysConstants.fallbackTarget
                )
            }
            Text(mode == .focus
                ? TrainerCyclePlanText.volume(start: meters(start), peak: meters(peak))
                : TrainerText.volumeSummary(start: start, peak: peak, weeks: weeks, dated: datedTarget))
                .font(.caption).foregroundStyle(BrandColors.dim)
            Text(TrainerText.weeklyHint).font(.caption).foregroundStyle(BrandColors.dim)
        }
    }

    private var showsProgression: Bool { mode == .focus && form.isProgressive }

    private func canRaisePeak(_ peak: Int) -> Bool {
        guard peak < TrainerConstants.peakKilometersCeiling else { return false }
        return mode != .focus || isEditing || reach(peak + 1) > peak
    }

    private var chosenStartChoice: TrainerStartChoice { startChoice ?? (mode == .focus ? .monday : .today) }

    private var startDay: Day {
        switch chosenStartChoice {
        case .today: model.currentDay
        case .monday: TrainerStartDates.nextMonday(from: model.currentDay)
        case .date: max(Day.today(now: startDate), model.currentDay)
        }
    }

    private var startCard: some View {
        TrainerStartCard(
            choice: Binding(get: { chosenStartChoice }, set: { startChoice = $0 }), date: $startDate, start: startDay, today: model.currentDay,
            cycleWeeks: mode == .focus ? form.weeks : nil, startsAfterTarget: startsAfterTarget
        )
    }

    private var startsAfterTarget: Bool {
        let start = isEditing ? TrainerStartDates.pending(model.plan, today: model.currentDay) : startDay
        return TrainerStartDates.precedes(target()?.date, start: start)
    }

    private var races: [TrainerRaceOption] {
        let options = model.raceOptions()
        guard isEditing, let target = model.plan?.target, target.kind == .race, let id = target.raceId, let day = target.date,
              !options.contains(where: { $0.id == id }) else { return options }
        return [TrainerRaceOption(id: id, name: target.name, day: day, distance: target.distanceMeters ?? 0, goalSeconds: target.goalSeconds)] + options
    }

    private var selectedRace: TrainerRaceOption? { races.first { $0.id == raceId } }

    private func canCreate(_ shortfall: TrainerStartShortfall?) -> Bool {
        guard shortfall == nil else { return false }
        return switch mode {
        case .race: selectedRace != nil && !startsAfterTarget
        case .focus: true
        case .paceDistance: !startsAfterTarget
        }
    }

    @ViewBuilder
    private var targetCard: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s2) {
            switch mode {
            case .race:
                if races.isEmpty {
                    Text(TrainerText.noRaces).font(.footnote).foregroundStyle(BrandColors.dim)
                } else {
                    Menu {
                        Picker(TrainerText.raceLabel, selection: $raceId) {
                            ForEach(races) { race in
                                Text(raceTitle(race)).tag(Optional(race.id))
                            }
                        }
                    } label: {
                        DSLaneGroup {
                            DSLane(title: TrainerText.raceLabel, value: selectedRace.map(raceTitle) ?? "", style: .text, showsChevron: true)
                        }
                    }
                    .buttonStyle(.plain)
                }
            case .focus:
                TrainerFocusCard(form: $form)
            case .paceDistance:
                DSLaneGroup {
                    DSStepperLane(
                        title: TrainerText.goalPaceLabel, value: WorkoutFormat.clock(Double(goalPace)),
                        canDecrement: goalPace - TrainerConstants.goalPaceStep >= TrainerConstants.goalPaceRange.lowerBound,
                        canIncrement: goalPace + TrainerConstants.goalPaceStep <= TrainerConstants.goalPaceRange.upperBound,
                        onDecrement: { goalPace -= TrainerConstants.goalPaceStep }, onIncrement: { goalPace += TrainerConstants.goalPaceStep }
                    )
                    DSStepperLane(
                        title: TrainerText.distanceLabel, value: TrainerText.weeklyValue(goalKilometers),
                        canDecrement: goalKilometers > TrainerConstants.goalDistanceRange.lowerBound,
                        canIncrement: goalKilometers < TrainerConstants.goalDistanceRange.upperBound,
                        onDecrement: { goalKilometers -= 1 }, onIncrement: { goalKilometers += 1 }
                    )
                }
                deadlineControls
            }
        }
    }

    @ViewBuilder
    private var deadlineControls: some View {
        DSLaneGroup {
            DSLaneToggle(title: TrainerText.deadlineToggle, isOn: $hasDeadline)
            if hasDeadline {
                DSLaneDate(title: TrainerText.deadlineLabel, selection: $deadline, range: Date.now...)
                    .environment(\.locale, TrainerConstants.locale)
            }
        }
    }

    private var lightWeeksCard: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s2) {
            Text(TrainerText.lightWeeksTitle).font(.subheadline).foregroundStyle(BrandColors.text)
            DSFlowLayout(spacing: DSSpacing.s2) {
                ForEach(model.previewLightWeekStarts(from: startDay), id: \.iso) { start in
                    let marked = lightWeeks.contains(start)
                    DSFilterChip(title: TrainerText.dayMonth(start), isSelected: marked) {
                        if marked { lightWeeks.remove(start) } else { lightWeeks.insert(start) }
                    }
                }
            }
            Text(TrainerText.lightWeeksHint).font(.caption).foregroundStyle(BrandColors.dim)
        }
        .padding(.top, DSSpacing.s2)
    }

    private var pacesCard: some View {
        let paces = TrainerEngine.previewing(model.previewPaces(), overrides: paceOverrides)
        return VStack(alignment: .leading, spacing: DSSpacing.s2) {
            DSLaneGroup {
                DSLane(title: TrainerText.paceLane(TrainerText.paceEasy, runs: paces.easyRuns), value: WorkoutFormat.clock(paces.easy))
                DSLane(title: TrainerText.paceLane(TrainerText.paceThreshold, runs: paces.thresholdRuns), value: WorkoutFormat.clock(paces.threshold))
                DSLane(title: TrainerText.paceLane(TrainerText.paceVo2, runs: paces.vo2Runs), value: WorkoutFormat.clock(paces.vo2max))
            }
            ForEach(sourceLines(paces), id: \.self) { line in
                Text(line).font(.caption).foregroundStyle(BrandColors.dim)
            }
        }
    }

    private func sourceLines(_ paces: TrainerPaces) -> [String] {
        [
            TrainerText.paceSource(
                TrainerText.thresholdName, pace: paces.threshold, source: paces.thresholdSource, runs: paces.thresholdWorkRuns,
                work: TrainerText.thresholdRuns
            ),
            TrainerText.paceSource(
                TrainerText.vo2Name, pace: paces.vo2max, source: paces.vo2Source, runs: paces.vo2WorkRuns, work: TrainerText.vo2Runs
            ),
        ].compactMap { $0 }
    }

    private func raceTitle(_ race: TrainerRaceOption) -> String {
        "\(race.name) · \(TrainerText.dayMonth(race.day))"
    }

    private func save() {
        Task {
            if let edit = currentEdit { await model.saveEdit(edit) }
            closeModal()
        }
    }

    private func openReview() {
        guard let draft else { return }
        review = model.previewPlan(draft)
    }

    private func profileRequest(_ shortfall: TrainerStartShortfall?) -> TrainerPlanProfileRequest? {
        guard !isEditing, strengthLoaded, startKilometers != nil, canCreate(shortfall), !weeklyMeters.isEmpty, let draft else { return nil }
        return TrainerPlanProfileRequest(draft: draft, weeklyMeters: weeklyMeters)
    }

    private var draft: TrainerPlanDraft? {
        guard let target = target() else { return nil }
        return TrainerPlanDraft(
            target: target, structure: structure, strength: strength, startMeters: meters(chosenStart), peakMeters: meters(chosenPeak),
            lightWeeks: lightWeeks.filter { $0 >= startDay.isoWeekStart }.sorted(), longMode: longMode, dayPreference: dayPreference, paceOverrides: paceOverrides, start: startDay,
            hills: hills
        )
    }

    private func target() -> TrainerTarget? {
        var target = goal()
        target?.allowsLongerEasyRuns = longerEasyRuns
        return target
    }

    private func goal() -> TrainerTarget? {
        switch mode {
        case .race:
            guard let race = selectedRace else { return nil }
            return TrainerTarget(kind: .race, name: race.name, raceId: race.id, date: race.day, distanceMeters: race.distance, goalSeconds: race.goalSeconds)
        case .focus:
            return form.target(peakMeters: meters(peakKilometers ?? chosenStart))
        case .paceDistance:
            return TrainerTarget(
                kind: .paceDistance, name: TrainerText.paceGoalName(pace: goalPace, kilometers: goalKilometers),
                date: hasDeadline ? Day.today(now: deadline) : nil,
                distanceMeters: Double(goalKilometers) * TrainerConstants.metersPerKilometer, goalPace: Double(goalPace)
            )
        }
    }
}
