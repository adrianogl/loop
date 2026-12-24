import Insights
import SwiftUI
import LoopCore

struct TrainerAdjustView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    let entry: TrainerAdjustEntry
    @State private var text = ""
    @State private var chip: TrainerAdjustChip?
    @State private var selectedDay: Day?
    @State private var proposal: TrainerAdjustProposal?
    @State private var notice: String?
    @State private var sheet: TrainerAdjustSheet?
    @State private var from = Date.now
    @State private var hasUntil = false
    @State private var until = Date.now.addingTimeInterval(TrainerConstants.defaultRequestSeconds)
    @State private var planAtOpen: TrainerPlan?
    @State private var started = false
    @State private var applying = false
    @State private var showsWatchNote = false
    @State private var closesOnChange = false
    @State private var previewTask: Task<Void, Never>?
    @State private var moveFrom: Day?
    @State private var moveTo: Day?
    @State private var keptDays: Set<Day> = []
    @State private var showsProposal = false
    @FocusState private var focused: Bool

    private typealias T = TrainerAdjustText
    private typealias C = TrainerAdjustConstants
    private var model: TrainerModel { app.trainer }

    var body: some View {
        DSModalStack {
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: DSSpacing.s4) {
                        header
                        if showsProposal, let proposal {
                            let headline = T.headline(proposal.summary)
                            DSAnswerHeadline(primary: headline.primary, secondary: headline.secondary)
                            TrainerAdjustProposalCard(proposal: proposal, showsWatchNote: showsWatchNote, keptDays: $keptDays)
                            if case .request = proposal.action { period }
                        } else {
                            if proposal == nil, !applying, let week = model.reclosableWeek() { recloseNotice(week) }
                            dayStrip
                            TrainerAdjustActionGroups(selected: chip, workout: moveOrigin.flatMap(model.movableWorkout(on:)), onSelect: select) {
                                expanded
                            }
                            if chip == nil { status }
                            field
                        }
                    }
                    .id(C.resultAnchor)
                    .padding(.horizontal, BrandConstants.screenPadding)
                    .padding(.top, DSSpacing.s5)
                    .padding(.bottom, DSSpacing.s6)
                }
                .background(BrandBackground())
                .safeAreaInset(edge: .bottom) {
                    if let proposal { actions(proposal) }
                }
                .onChange(of: proposal) { _, value in
                    keptDays = []
                    if value == nil { showsProposal = false }
                }
                .onChange(of: showsProposal) { _, _ in
                    proxy.scrollTo(C.resultAnchor, anchor: .top)
                }
            }
            .navigationTitle(T.title)
            .toolbarVisibility(.hidden, for: .navigationBar)
            .dsModal(item: $sheet, onDismiss: closeIfChanged) { content(for: $0) }
        }
        .presentationDragIndicator(.visible)
        .presentationSizing(.page)
        .task { start() }
        .onChange(of: from) { _, _ in refreshRequest() }
        .onChange(of: hasUntil) { _, _ in refreshRequest() }
        .onChange(of: until) { _, _ in refreshRequest() }
        .onChange(of: selectedDay) { _, _ in
            refreshLightWeek()
            refreshPostpone()
            refreshMove()
        }
    }

    private var header: some View {
        HStack {
            Text(T.title).font(.headline).foregroundStyle(BrandColors.text)
            Spacer()
            Button(T.close) { dismiss() }.buttonStyle(.ds(.text)).fixedSize()
        }
    }

    private func recloseNotice(_ week: TrainerWeek) -> some View {
        VStack(alignment: .leading, spacing: DSSpacing.s1) {
            Text(T.warningMark + T.recloseNotice(week.number))
                .font(.footnote)
                .foregroundStyle(BrandColors.attentionText)
                .fixedSize(horizontal: false, vertical: true)
            Button(T.recloseButton) { proposeReclose() }
                .buttonStyle(.ds(.text))
                .disabled(model.isWorking)
        }
    }

    @ViewBuilder
    private var expanded: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s2) {
            if chip == .postponeWorkout { moveTargets }
            if chip == .pain {
                Button { sheet = .pain } label: {
                    DSLane(title: T.painRegions, showsChevron: true)
                }
                .buttonStyle(.cardLink)
            }
            status
        }
    }

    @ViewBuilder
    private var status: some View {
        if let notice {
            Text(T.warningMark + notice)
                .font(.footnote)
                .foregroundStyle(BrandColors.attentionText)
                .fixedSize(horizontal: false, vertical: true)
        }
        if model.isWorking && proposal == nil {
            HStack(spacing: DSSpacing.s2) {
                BrandLoader(size: .mini)
                Text(T.thinking).font(.footnote).foregroundStyle(BrandColors.dim)
            }
        }
    }

    private func proposeReclose() {
        chip = nil
        notice = nil
        proposal = nil
        previewTask?.cancel()
        previewTask = Task {
            let result = await model.recloseProposal()
            guard !Task.isCancelled else { return }
            proposal = result
            notice = result == nil ? T.noReclose : nil
        }
    }

    private var field: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s2) {
            DSSectionTitle(T.otherLabel)
            TextField(T.placeholder, text: $text, axis: .vertical)
                .lineLimit(1...4)
                .focused($focused)
                .submitLabel(.send)
                .onSubmit { send(.change) }
                .padding(.horizontal, DSSpacing.s4)
                .padding(.vertical, DSSpacing.s3)
                .frame(minHeight: C.fieldHeight)
                .background(BrandColors.card, in: RoundedRectangle(cornerRadius: DSRadius.control, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: DSRadius.control, style: .continuous).strokeBorder(BrandColors.cardBorder, lineWidth: 1))
            HStack {
                Button { send(.ask) } label: { Label(T.ask, systemImage: C.askSymbol) }
                    .buttonStyle(.ds(.text))
                    .disabled(applying)
                Spacer(minLength: DSSpacing.s3)
                Button(T.requestChange) { send(.change) }
                    .buttonStyle(.ds(.text))
                    .disabled(!canRequest || applying)
            }
        }
        .padding(.top, DSSpacing.s2)
    }

    @ViewBuilder
    private var dayStrip: some View {
        let cells = model.adjustDayCells()
        if cells.contains(where: \.isSelectable) {
            VStack(alignment: .leading, spacing: DSSpacing.s2) {
                DSSectionTitle(T.dayStripLabel)
                TrainerAdjustDayStrip(cells: cells, selected: $selectedDay)
                if let cell = cells.first(where: { $0.day == selectedDay }) {
                    Text(T.selectedDay(cell)).font(.caption).foregroundStyle(BrandColors.dim)
                }
            }
        }
    }

    @ViewBuilder
    private var moveTargets: some View {
        if let moveFrom, let workout = model.movableWorkout(on: moveFrom) {
            let targets = model.moveTargets(from: moveFrom)
            VStack(alignment: .leading, spacing: DSSpacing.s2) {
                Text(T.moveTargetsLabel(workout)).font(.subheadline).foregroundStyle(BrandColors.text)
                DSFlowLayout(spacing: DSSpacing.s2) {
                    ForEach(targets, id: \.day.iso) { target in
                        DSFilterChip(title: T.moveTargetChip(target), isSelected: moveTo == target.day) { proposeMove(from: moveFrom, to: target.day) }
                            .disabled(!target.available)
                            .opacity(target.available ? 1 : DSButtonConstants.disabledOpacity)
                    }
                }
                Text(T.moveTargetsNote).font(.caption).foregroundStyle(BrandColors.dim)
            }
        }
    }

    private var period: some View {
        DSLaneGroup {
            DSLaneDate(title: T.from, selection: $from, range: TrainerWeekBoard.date(today)...)
            DSLaneToggle(title: T.untilToggle, isOn: $hasUntil)
            if hasUntil {
                DSLaneDate(title: T.until, selection: $until, range: from...)
            }
        }
        .environment(\.locale, TrainerConstants.locale)
    }

    @ViewBuilder
    private func actions(_ proposal: TrainerAdjustProposal) -> some View {
        VStack(spacing: DSSpacing.s1) {
            if showsProposal {
                Button { apply(proposal) } label: {
                    HStack(spacing: DSSpacing.s2) {
                        if applying || model.isWorking { BrandLoader(size: .mini) }
                        Text(applying ? T.applying : applyTitle(proposal))
                    }
                }
                .buttonStyle(.ds(.primary))
                .disabled(applying || model.isWorking)
                if !applying {
                    Button(T.discard) { discard() }
                        .buttonStyle(.ds(.text))
                }
            } else {
                Button(T.seeProposal) { showsProposal = true }
                    .buttonStyle(.ds(.primary))
            }
        }
        .padding(.horizontal, BrandConstants.screenPadding)
        .padding(.vertical, DSSpacing.s2)
        .background(BrandBackground())
    }

    @ViewBuilder
    private func content(for sheet: TrainerAdjustSheet) -> some View {
        switch sheet {
        case .edit(let target): TrainerEditWorkoutView(iso: target.day.iso, initialSwap: target.swap)
        case .planForm: TrainerNewPlanView(isEditing: true)
        case .pain: TrainerPainSheet()
        case .reorder: TrainerReorderView()
        case .chat(let question):
            TrainerChatSheet(autoQuestion: question, onSwap: showSwap, onRequest: { prefill in
                text = prefill.text
                if prefill.category == .pain { chip = .pain }
                propose(prefill.category, text: prefill.text)
            })
        }
    }

    private var canRequest: Bool {
        !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || chip == .pain
    }

    private var today: Day { model.currentDay }

    private var moveOrigin: Day? {
        moveFrom ?? entry.day.flatMap { model.movableWorkout(on: $0) != nil ? $0 : nil } ?? model.firstMovableDay()
            ?? selectedDay.flatMap { model.movableWorkout(on: $0) != nil ? $0 : nil }
    }

    private func start() {
        guard !started else { return }
        started = true
        planAtOpen = model.plan
        showsWatchNote = TrainerSendStore().settings().auto != nil
        selectedDay = TrainerAdjustRouter.preselectedDay(requested: entry.day, adjustable: model.adjustableDays(), today: today)
        from = TrainerWeekBoard.date(TrainerAdjustRouter.requestFrom(selectedDay: selectedDay, today: today))
        if let preset = entry.chip { select(preset) }
    }

    private func select(_ item: TrainerAdjustChip) {
        guard !applying else { return }
        chip = item
        notice = nil
        discard()
        switch TrainerAdjustRouter.flow(for: item, selectedDay: selectedDay, focusDay: selectedDay ?? entry.day, today: today) {
        case .editDay(let day):
            closesOnChange = true
            sheet = .edit(TrainerAdjustEditTarget(day: day, swap: nil))
        case .noDay:
            notice = T.noDay
        case .lightWeek(let start):
            proposeLightWeek(start)
        case .postponeLong(let start):
            proposePostpone(start)
        case .moveWorkout(let day):
            startMove(day)
        case .reorderWeek:
            closesOnChange = true
            sheet = .reorder
        case .request(let category):
            if text.isEmpty { text = TrainerConstants.shortcuts.first { $0.category == category }?.prefix ?? "" }
            focused = true
        case .planForm:
            closesOnChange = true
            sheet = .planForm
        }
    }

    private func send(_ intent: TrainerAdjustIntent) {
        guard intent == .ask || canRequest, !applying, let plan = model.plan else { return }
        focused = false
        notice = nil
        switch TrainerAdjustRouter.submit(text: text, chip: chip, intent: intent, plan: plan, today: today, isVisible: model.isVisible) {
        case .chat(let question): sheet = .chat(question.isEmpty ? nil : question)
        case .swap(let swap): showSwap(swap)
        case .request(let category): propose(category, text: text)
        }
    }

    private func showSwap(_ swap: TrainerChatSwap) {
        notice = nil
        previewTask?.cancel()
        proposal = model.swapProposal(swap)
        if proposal == nil { notice = T.noSwap }
    }

    private func propose(_ category: TrainerRequestCategory, text body: String, keepsCurrent: Bool = false) {
        if !keepsCurrent { proposal = nil }
        previewTask?.cancel()
        let request = currentRequest(category, text: body)
        previewTask = Task {
            let result = await model.requestProposal(request)
            guard !Task.isCancelled, request == currentRequest(category, text: body) else { return }
            proposal = result
        }
    }

    private func currentRequest(_ category: TrainerRequestCategory, text body: String) -> TrainerRequest {
        TrainerAdjustRouter.request(category: category, text: body, from: Day.today(now: from), until: hasUntil ? Day.today(now: until) : nil)
    }

    private func proposeLightWeek(_ start: Day) {
        previewTask?.cancel()
        previewTask = Task {
            let result = await model.lightWeekProposal(start)
            guard !Task.isCancelled, chip == .lighterWeek else { return }
            proposal = result
            notice = result == nil ? T.noLightWeek : nil
        }
    }

    private func refreshRequest() {
        guard !applying, case .request(let request) = proposal?.action else { return }
        propose(request.category, text: request.text, keepsCurrent: true)
    }

    private func proposePostpone(_ start: Day) {
        previewTask?.cancel()
        proposal = model.longPostponeProposal(week: start)
        notice = proposal == nil ? T.noPostpone : nil
    }

    private func refreshPostpone() {
        guard !applying, chip == .postponeLong, let selectedDay else { return }
        proposePostpone(selectedDay.isoWeekStart)
    }

    private func startMove(_ focus: Day?) {
        previewTask?.cancel()
        moveTo = nil
        if let focus, let move = model.undoableMove(on: focus) {
            moveFrom = nil
            proposal = model.undoMoveProposal(move)
            notice = proposal == nil ? T.noMove : nil
            return
        }
        let requested = entry.day.flatMap { model.movableWorkout(on: $0) != nil ? $0 : nil }
        let origin = requested ?? model.firstMovableDay() ?? focus.flatMap { model.movableWorkout(on: $0) != nil ? $0 : nil }
        moveFrom = origin
        guard let origin else {
            notice = T.noMove
            return
        }
        guard let first = model.moveTargets(from: origin).first(where: \.available) else {
            notice = T.noMoveTarget
            return
        }
        proposeMove(from: origin, to: first.day)
    }

    private func proposeMove(from origin: Day, to target: Day) {
        guard !applying else { return }
        moveTo = target
        proposal = model.moveProposal(from: origin, to: target)
        notice = proposal == nil ? T.noMoveTarget : nil
    }

    private func refreshMove() {
        guard !applying, chip == .postponeWorkout, let selectedDay, selectedDay != moveFrom, model.movableWorkout(on: selectedDay) != nil else { return }
        proposal = nil
        notice = nil
        moveFrom = selectedDay
        moveTo = nil
        if let first = model.moveTargets(from: selectedDay).first(where: \.available) {
            proposeMove(from: selectedDay, to: first.day)
        } else {
            notice = T.noMoveTarget
        }
    }

    private func refreshLightWeek() {
        guard !applying, chip == .lighterWeek, let selectedDay else { return }
        proposal = nil
        proposeLightWeek(selectedDay.isoWeekStart)
    }

    private func discard() {
        previewTask?.cancel()
        proposal = nil
        showsProposal = false
    }

    private func applyTitle(_ proposal: TrainerAdjustProposal) -> String {
        let kept = proposal.rows.filter { keptDays.contains($0.day) }.count
        guard proposal.choosesDays, kept > 0 else { return T.apply }
        return T.applyCount(proposal.rows.count - kept, of: proposal.rows.count)
    }

    private func apply(_ proposal: TrainerAdjustProposal) {
        guard !applying else { return }
        applying = true
        previewTask?.cancel()
        Task {
            await model.apply(proposal, keeping: proposal.choosesDays ? keptDays : [])
            dismiss()
        }
    }

    private func closeIfChanged() {
        defer { closesOnChange = false }
        if closesOnChange, model.plan != planAtOpen { dismiss() }
    }
}
