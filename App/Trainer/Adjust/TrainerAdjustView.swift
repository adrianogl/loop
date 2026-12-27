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
    @State private var newDay: Day?
    @State private var keptDays: Set<Day> = []
    @State private var showsProposal = false
    @State private var isReading = false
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
                            TrainerAdjustActionGroups(selected: chip, day: selectedCell, isLightWeek: model.isLightWeek(focusWeek), endWeekHint: model.endWeekHint, onSelect: select) {
                                expanded
                            }
                            if chip == nil || hidesChip { status }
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
            refreshChangeDay()
        }
    }

    private var header: some View {
        DSModalHeader(title: T.title)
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
            if chip == .changeDay { changeTargets }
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
        if (model.isWorking || isReading) && proposal == nil {
            HStack(spacing: DSSpacing.s2) {
                BrandLoader(size: .mini)
                Text(isReading ? TrainerAskedChangeConstants.thinking : T.thinking).font(.footnote).foregroundStyle(BrandColors.dim)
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
                    .disabled(!canRequest || applying || isReading)
            }
            if readsWithGemini {
                Text(TrainerAskedChangeConstants.notice).font(.caption).foregroundStyle(BrandColors.dim).fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.top, DSSpacing.s2)
    }

    @ViewBuilder
    private var dayStrip: some View {
        let cells = model.adjustDayCells()
        if cells.contains(where: \.isSelectable) {
            TrainerAdjustDayStrip(cells: cells, selected: $selectedDay)
        }
    }

    @ViewBuilder
    private var changeTargets: some View {
        if let selectedDay {
            let targets = model.dayChangeTargets(from: selectedDay)
            DSFlowLayout(spacing: DSSpacing.s2) {
                ForEach(targets) { target in
                    DSFilterChip(title: target.label, isSelected: newDay == target.day) { proposeChange(from: selectedDay, to: target) }
                }
            }
            if let proposal {
                Text(proposal.summary).font(.caption).foregroundStyle(BrandColors.dim).fixedSize(horizontal: false, vertical: true)
            } else if !targets.isEmpty, notice == nil {
                Text(T.chooseDay).font(.caption).foregroundStyle(BrandColors.dim)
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

    private var selectedCell: TrainerAdjustDayCell? {
        model.adjustDayCells().first { $0.day == selectedDay && $0.isSelectable }
    }

    private var focusWeek: Day { (selectedDay ?? entry.day ?? today).isoWeekStart }

    private var hidesChip: Bool {
        switch chip {
        case .changeDay: selectedCell == nil
        case .editWorkout: selectedCell?.isEditable != true
        default: false
        }
    }

    private var selectableDays: [Day] {
        let days = model.adjustDayCells().filter(\.isSelectable).map(\.day)
        guard let day = entry.day, model.dayChangeTargets(from: day).contains(where: \.kind.goesBack) else { return days }
        return days + [day]
    }

    private func start() {
        guard !started else { return }
        started = true
        planAtOpen = model.plan
        showsWatchNote = TrainerSendStore().settings().auto != nil
        selectedDay = TrainerAdjustRouter.preselectedDay(requested: entry.day, adjustable: selectableDays, today: today)
        from = TrainerWeekBoard.date(TrainerAdjustRouter.requestFrom(selectedDay: selectedDay, today: today))
        if let preset = entry.chip { select(preset) }
    }

    private func select(_ item: TrainerAdjustChip) {
        guard !applying else { return }
        discard()
        chip = item
        notice = nil
        switch TrainerAdjustRouter.flow(for: item, selectedDay: selectedDay, focusDay: selectedDay ?? entry.day, today: today) {
        case .editDay(let day):
            closesOnChange = true
            sheet = .edit(TrainerAdjustEditTarget(day: day, swap: nil))
        case .noDay:
            notice = T.noDay
        case .lightWeek(let start):
            proposeLightWeek(start)
        case .changeDay(let day):
            startChange(day)
        case .reorderWeek:
            closesOnChange = true
            sheet = .reorder
        case .endWeek:
            proposeEndWeek()
        case .request(let category):
            if text.isEmpty { text = TrainerConstants.shortcuts.first { $0.category == category }?.prefix ?? "" }
            focused = true
        }
    }

    private func send(_ intent: TrainerAdjustIntent) {
        guard intent == .ask || canRequest, !applying, !isReading, let plan = model.plan else { return }
        focused = false
        notice = nil
        if intent == .change, chip != .pain, readsWithGemini { return read(text) }
        submit(intent, plan: plan)
    }

    private var readsWithGemini: Bool { app.gemini.block(.conversation) == nil }

    private func read(_ body: String) {
        let days = TrainerAskedChangeReader.days(workouts: model.plan?.workouts ?? [], today: today, isVisible: model.isVisible)
        previewTask?.cancel()
        proposal = nil
        isReading = true
        previewTask = Task {
            let answer = await app.gemini.write(TrainerAskedChangeReader.prompt(body, days: days), use: .conversation)
            isReading = false
            guard !Task.isCancelled, body == text, let plan = model.plan else { return }
            guard case .text(let reply) = answer, let change = TrainerAskedChangeReader.change(reply, days: days, today: today) else {
                return submit(.change, plan: plan)
            }
            show(change, text: body)
        }
    }

    private func show(_ change: TrainerAskedChange, text body: String) {
        switch change {
        case .swap(let first, let second): showSwap(TrainerChatSwap(first: first, second: second))
        case .move(let origin, let day):
            guard let target = model.dayChangeTargets(from: origin).first(where: { $0.day == day }) else { return notice = T.noChangeDay }
            proposal = model.dayChangeProposal(from: origin, to: target)
            notice = proposal == nil ? T.noChangeDay : nil
        case .edit(let day):
            guard model.adjustableDays().contains(day) else { return notice = T.noDay }
            closesOnChange = true
            sheet = .edit(TrainerAdjustEditTarget(day: day, swap: nil))
        case .lightWeek(let start):
            guard !model.isLightWeek(start) else { return notice = T.noLightWeek }
            chip = .lighterWeek
            proposeLightWeek(start)
        case .request(let category, let start, let end):
            if category == .pain { chip = .pain }
            if let start { from = TrainerWeekBoard.date(start) }
            hasUntil = end != nil
            if let end { until = TrainerWeekBoard.date(end) }
            propose(category, text: body)
        case .question(let question): notice = question
        }
    }

    private func submit(_ intent: TrainerAdjustIntent, plan: TrainerPlan) {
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

    private func proposeEndWeek() {
        previewTask = Task {
            let result = await model.endWeekProposal()
            guard !Task.isCancelled, chip == .endWeek else { return }
            proposal = result
            showsProposal = result != nil
            notice = result != nil ? nil : model.endableWeek == nil ? TrainerEndWeekText.unavailable : TrainerEndWeekText.notReady
        }
    }

    private func refreshRequest() {
        guard !applying, case .request(let request) = proposal?.action else { return }
        propose(request.category, text: request.text, keepsCurrent: true)
    }

    private func startChange(_ day: Day) {
        newDay = nil
        let targets = model.dayChangeTargets(from: day)
        if let back = targets.first(where: \.kind.goesBack) {
            proposeChange(from: day, to: back)
        } else {
            notice = targets.isEmpty ? T.noChangeDay : nil
        }
    }

    private func proposeChange(from origin: Day, to target: TrainerDayChangeTarget) {
        guard !applying else { return }
        previewTask?.cancel()
        newDay = target.day
        proposal = model.dayChangeProposal(from: origin, to: target)
        notice = proposal == nil ? T.noChangeDay : nil
    }

    private func refreshChangeDay() {
        guard !applying, chip == .changeDay, let selectedDay else { return }
        discard()
        startChange(selectedDay)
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
        if chip == .endWeek { chip = nil }
    }

    private func applyTitle(_ proposal: TrainerAdjustProposal) -> String {
        if proposal.action.endsWeek { return T.endWeek }
        let kept = proposal.rows.filter { keptDays.contains($0.day) }.count
        guard proposal.choosesDays, kept > 0 else { return T.apply }
        return T.applyCount(proposal.rows.count - kept, of: proposal.rows.count)
    }

    private func apply(_ proposal: TrainerAdjustProposal) {
        guard !applying else { return }
        applying = true
        previewTask?.cancel()
        Task {
            if proposal.action.endsWeek {
                await app.endWeek(proposal)
            } else {
                await model.apply(proposal, keeping: proposal.choosesDays ? keptDays : [])
            }
            dismiss()
        }
    }

    private func closeIfChanged() {
        defer { closesOnChange = false }
        if closesOnChange, model.plan != planAtOpen { dismiss() }
    }
}
