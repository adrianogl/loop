import Insights
import SwiftUI
import LoopCore
import WorkoutAnalysis

struct TrainerNewPlanView: View {
    var isEditing = false
    var suggestedVolumes: (start: Int, peak: Int)? = nil
    var suggestedDays: TrainerDayPreference? = nil
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    @State private var mode = TrainerTargetMode.race
    @State private var raceId: UUID?
    @State private var text = ""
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
    @State private var paceOverrides: [TrainerPaceKind: Double] = [:]
    @State private var preview: [TrainerChange] = []
    @State private var prefilled = false

    private var model: TrainerModel { app.trainer }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    section(TrainerText.goalLabel, first: true)
                    Picker("", selection: $mode) {
                        Text(TrainerText.targetRace).tag(TrainerTargetMode.race)
                        Text(TrainerText.targetText).tag(TrainerTargetMode.text)
                        Text(TrainerText.paceDistanceTarget).tag(TrainerTargetMode.paceDistance)
                    }
                    .pickerStyle(.segmented)
                    targetCard
                    section(TrainerText.volumeSection)
                    volumeCard
                    if !isEditing { lightWeeksCard }
                    section(TrainerText.daysSection)
                    daysCards
                    section(followsStrengthPlan ? TrainerText.strengthLongSection : TrainerText.longModeTitle)
                    if followsStrengthPlan { strengthLink }
                    TrainerLongModeCard(mode: longMode, suggestion: model.longSuggestion) { longMode = $0 }
                    section(TrainerText.pacesSection)
                    if isEditing {
                        TrainerPaceEditCard(
                            history: model.previewPaces(), racePace: target().flatMap { TrainerEngine.racePace($0) },
                            isGoal: mode == .paceDistance, overrides: $paceOverrides
                        )
                        TrainerEditPreviewCard(lines: TrainerText.previewLines(preview))
                    } else {
                        if model.previewPaces().easyRuns == 0 {
                            TrainerRecentRaceCard(overrides: $paceOverrides)
                        }
                        pacesCard
                    }
                    Button { create() } label: {
                        HStack(spacing: 8) {
                            if model.isWorking { BrandLoader(size: .mini) }
                            Text(primaryTitle)
                        }
                    }
                        .buttonStyle(.ds(.primary))
                        .disabled(!canCreate || model.isWorking)
                        .opacity(canCreate ? 1 : 0.5)
                }
                .padding(.horizontal, BrandConstants.screenPadding)
                .padding(.top, 8)
                .padding(.bottom, 24)
            }
            .background(BrandBackground())
            .navigationTitle(isEditing ? TrainerText.editPlanTitle : TrainerText.newPlanTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(TrainerText.cancel) { dismiss() } }
                if isEditing {
                    ToolbarItem(placement: .confirmationAction) {
                        Button(TrainerText.save) { create() }.disabled(!canCreate || model.isWorking)
                    }
                }
            }
            .navigationDestination(for: TrainerRoute.self) { _ in TrainerStrengthView() }
        }
        .onChange(of: currentEdit) { _, edit in preview = edit.map(model.previewEdit) ?? [] }
        .task {
            await model.load()
            prefill()
            if !isEditing, startKilometers == nil { applySuggestion() }
            if raceId == nil { raceId = model.raceOptions().first?.id }
            if startKilometers == nil { useSuggestion() }
            if !strengthLoaded {
                strengthLoaded = true
                strength = model.strengthPlan == nil ? model.previewStrength() : model.strengthSessions
            }
        }
    }

    private var primaryTitle: String {
        isEditing ? TrainerText.saveEditButton : mode == .race ? TrainerText.createButton : TrainerText.createTextButton
    }

    private var currentEdit: TrainerEdit? {
        guard isEditing, prefilled, let target = target() else { return nil }
        return model.makeEdit(
            target: target, startMeters: Double(chosenStart) * TrainerConstants.metersPerKilometer,
            peakMeters: Double(chosenPeak) * TrainerConstants.metersPerKilometer, structure: structure, longMode: longMode,
            paceOverrides: paceOverrides, dayPreference: dayPreference, outAndBack: false
        )
    }

    private var daysCards: some View {
        let peak = Double(chosenPeak) * TrainerConstants.metersPerKilometer
        let paces = isEditing ? model.plan?.paces ?? model.previewPaces() : model.previewPaces()
        let goal = target() ?? TrainerDaysConstants.fallbackTarget
        let ranges = volumeRanges(paces: paces, target: goal)
        return TrainerDaysCards(
            preference: Binding(get: { dayPreference }, set: { next in
                dayPreference = next
                structure = TrainerEngine.suggestedStructure(next)
            }),
            structure: $structure, strength: $strength,
            suggested: TrainerEngine.suggestedStructure(dayPreference),
            meters: TrainerEngine.peakWeekMeters(structure: structure, peakMeters: peak, paces: paces, target: goal),
            peakMeters: peak,
            warnings: TrainerEngine.dayWarnings(structure: structure, strength: followsStrengthPlan ? model.strengthSessions : strength, peakMeters: peak, paces: paces, target: goal),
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
            DSRow(title: TrainerText.strengthTitle, subtitle: sessions.isEmpty ? TrainerText.strengthCardEmpty : TrainerText.strengthSummary(sessions), accessory: .chevron)
                .brandCard()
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
            mode = .text
            text = target.text ?? target.name
        case .paceDistance:
            mode = .paceDistance
            goalPace = Int((target.goalPace ?? Double(goalPace)).rounded())
            goalKilometers = Int(((target.distanceMeters ?? 0) / TrainerConstants.metersPerKilometer).rounded())
        }
        if let date = target.date, target.kind != .race {
            hasDeadline = true
            deadline = Calendar.current.date(from: DateComponents(year: date.year, month: date.month, day: date.day)) ?? deadline
        }
        startKilometers = volumes.start
        peakKilometers = volumes.peak
        dayPreference = current.dayPreference
        structure = current.structure
        strength = current.strength
        longMode = current.longMode
        paceOverrides = current.paceOverrides
        strengthLoaded = true
        applySuggestion()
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
        return model.volumeSuggestion(structure: structure, paces: paces, target: target() ?? TrainerDaysConstants.fallbackTarget)
    }

    private func kilometers(_ meters: Double) -> Int {
        Int((meters / TrainerConstants.metersPerKilometer).rounded())
    }

    private func useSuggestion() {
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
        max(peakKilometers ?? defaultPeak(for: chosenStart), chosenStart)
    }

    private func defaultPeak(for start: Int) -> Int {
        let meters = model.previewPeakMeters(start: Double(start) * TrainerConstants.metersPerKilometer)
        return Int((meters / TrainerConstants.metersPerKilometer).rounded())
    }

    private var datedTarget: Bool {
        mode == .race || hasDeadline
    }

    private var volumeCard: some View {
        let start = chosenStart
        let peak = chosenPeak
        let weeks = model.previewWeeksToPeak(
            start: Double(start) * TrainerConstants.metersPerKilometer, peak: Double(peak) * TrainerConstants.metersPerKilometer
        )
        return VStack(alignment: .leading, spacing: 8) {
            suggestionBox
            DSCardLabel(TrainerText.startTitle)
            Stepper(
                TrainerText.weeklyValue(start),
                value: Binding(get: { start }, set: { startKilometers = $0 }),
                in: TrainerConstants.weeklyKilometersRange
            )
            Text(TrainerText.normalAverage(model.normalVolume())).font(.footnote).foregroundStyle(BrandColors.dim)
            DSCardLabel(TrainerText.peakTitle)
            Stepper(
                TrainerText.weeklyValue(peak),
                value: Binding(get: { peak }, set: { peakKilometers = $0 }),
                in: start...TrainerConstants.peakKilometersCeiling
            )
            Text(TrainerText.volumeSummary(start: start, peak: peak, weeks: weeks, dated: datedTarget))
                .font(.footnote).foregroundStyle(BrandColors.dim)
            Text(TrainerText.weeklyHint).font(.caption2).foregroundStyle(BrandColors.dim)
        }
        .brandCard()
    }

    private var races: [TrainerRaceOption] {
        let options = model.raceOptions()
        guard isEditing, let target = model.plan?.target, target.kind == .race, let id = target.raceId, let day = target.date,
              !options.contains(where: { $0.id == id }) else { return options }
        return [TrainerRaceOption(id: id, name: target.name, day: day, distance: target.distanceMeters ?? 0, goalSeconds: target.goalSeconds)] + options
    }

    private var selectedRace: TrainerRaceOption? { races.first { $0.id == raceId } }

    private var canCreate: Bool {
        switch mode {
        case .race: selectedRace != nil
        case .text: !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        case .paceDistance: true
        }
    }

    @ViewBuilder
    private var targetCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            switch mode {
            case .race:
                DSCardLabel(TrainerText.raceLabel)
                if races.isEmpty {
                    Text(TrainerText.noRaces).font(.footnote).foregroundStyle(BrandColors.dim)
                } else {
                    Picker(TrainerText.raceLabel, selection: $raceId) {
                        ForEach(races) { race in
                            Text(raceTitle(race)).tag(Optional(race.id))
                        }
                    }
                    .pickerStyle(.menu)
                    .tint(BrandColors.text)
                }
            case .text:
                DSCardLabel(TrainerText.textLabel)
                TextField(TrainerText.textPlaceholder, text: $text, axis: .vertical)
                    .lineLimit(2...4)
                    .padding(10)
                    .background(BrandColors.track, in: RoundedRectangle(cornerRadius: DSRadius.control, style: .continuous))
                deadlineControls
            case .paceDistance:
                DSCardLabel(TrainerText.goalPaceLabel)
                Stepper(
                    "\(WorkoutFormat.clock(Double(goalPace)))/km", value: $goalPace,
                    in: TrainerConstants.goalPaceRange, step: TrainerConstants.goalPaceStep
                )
                DSCardLabel(TrainerText.distanceLabel)
                Stepper("\(goalKilometers) km", value: $goalKilometers, in: TrainerConstants.goalDistanceRange)
                deadlineControls
            }
        }
        .brandCard()
    }

    @ViewBuilder
    private var deadlineControls: some View {
        Toggle(TrainerText.deadlineToggle, isOn: $hasDeadline).font(.footnote)
        if hasDeadline {
            DatePicker(TrainerText.deadlineLabel, selection: $deadline, in: Date.now..., displayedComponents: .date)
                .font(.footnote)
                .environment(\.locale, TrainerConstants.locale)
        }
    }

    private var lightWeeksCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            DSCardLabel(TrainerText.lightWeeksTitle)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 4), spacing: 6) {
                ForEach(model.previewLightWeekStarts(), id: \.iso) { start in
                    let marked = lightWeeks.contains(start)
                    Button {
                        if marked { lightWeeks.remove(start) } else { lightWeeks.insert(start) }
                    } label: {
                        Text(TrainerText.dayMonth(start))
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(marked ? BrandColors.accent : BrandColors.dim)
                            .padding(.vertical, 6)
                            .frame(maxWidth: .infinity)
                            .background(marked ? BrandColors.accentGlow : BrandColors.track, in: RoundedRectangle(cornerRadius: DSRadius.small, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
            Text(TrainerText.lightWeeksHint).font(.caption2).foregroundStyle(BrandColors.dim)
        }
        .brandCard()
    }

    private var pacesCard: some View {
        let paces = TrainerEngine.previewing(model.previewPaces(), overrides: paceOverrides)
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                paceTile(paces.easy, TrainerText.paceEasy, runs: paces.easyRuns)
                paceTile(paces.threshold, TrainerText.paceThreshold, runs: paces.thresholdRuns)
                paceTile(paces.vo2max, TrainerText.paceVo2, runs: paces.vo2Runs)
            }
            ForEach(sourceLines(paces), id: \.self) { line in
                Text(line).font(.caption2).foregroundStyle(BrandColors.dim)
            }
        }
        .brandCard()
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

    private func paceTile(_ seconds: Double, _ label: String, runs: Int) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(WorkoutFormat.clock(seconds)).font(BrandFonts.number(19)).foregroundStyle(BrandColors.text)
            Text("\(label) · \(runs)").font(.caption2).foregroundStyle(BrandColors.dim)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(BrandColors.track, in: .dsInner)
    }

    private func raceTitle(_ race: TrainerRaceOption) -> String {
        "\(race.name) · \(TrainerText.dayMonth(race.day))"
    }

    private func create() {
        guard let target = target() else { return }
        if isEditing {
            Task {
                if let edit = currentEdit { await model.saveEdit(edit) }
                dismiss()
            }
            return
        }
        Task {
            await model.createPlan(
                target: target, structure: structure, strength: strength,
                startMeters: Double(chosenStart) * TrainerConstants.metersPerKilometer,
                peakMeters: Double(chosenPeak) * TrainerConstants.metersPerKilometer,
                lightWeeks: lightWeeks.sorted(), longMode: longMode, dayPreference: dayPreference,
                paceOverrides: paceOverrides
            )
            dismiss()
        }
    }

    private func target() -> TrainerTarget? {
        switch mode {
        case .race:
            guard let race = selectedRace else { return nil }
            return TrainerTarget(kind: .race, name: race.name, raceId: race.id, date: race.day, distanceMeters: race.distance, goalSeconds: race.goalSeconds)
        case .text:
            let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { return nil }
            return TrainerTarget(kind: .text, name: trimmed, date: hasDeadline ? Day.today(now: deadline) : nil, text: trimmed)
        case .paceDistance:
            return TrainerTarget(
                kind: .paceDistance, name: TrainerText.paceGoalName(pace: goalPace, kilometers: goalKilometers),
                date: hasDeadline ? Day.today(now: deadline) : nil,
                distanceMeters: Double(goalKilometers) * TrainerConstants.metersPerKilometer, goalPace: Double(goalPace)
            )
        }
    }
}
