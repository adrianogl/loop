import Insights
import SwiftUI
import LoopCore

struct StrengthPlanFormView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var draft: StrengthPlanDraft
    @State private var editing: TrainerStrengthDraft?
    @State private var confirmingEnd = false
    let today: Day
    let onSave: (StrengthPlan) -> Void
    let onEnd: () -> Void

    init(draft: StrengthPlanDraft, today: Day, onSave: @escaping (StrengthPlan) -> Void, onEnd: @escaping () -> Void = {}) {
        _draft = State(initialValue: draft)
        self.today = today
        self.onSave = onSave
        self.onEnd = onEnd
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                StrengthPlanFormContent(
                    draft: $draft, confirmingEnd: $confirmingEnd, today: today,
                    onEditSession: { editing = TrainerStrengthDraft(session: $0, isNew: false) },
                    onAddDay: addDay,
                    onSubmit: submit,
                    onEnd: {
                        onEnd()
                        dismiss()
                    }
                )
                .padding(.horizontal, BrandConstants.screenPadding)
                .padding(.top, 8)
                .padding(.bottom, 24)
            }
            .background(BrandBackground())
            .navigationTitle(draft.isNew ? StrengthPlanText.newTitle : StrengthPlanText.editTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(StrengthPlanText.cancel) { dismiss() } }
            }
            .sheet(item: $editing) { session in
                TrainerStrengthEditView(draft: session, blockedDays: blockedDays(for: session.session)) { apply($0) }
            }
        }
    }

    private func blockedDays(for session: TrainerStrengthSession) -> Set<Int> {
        Set(draft.sessions.filter { $0.id != session.id }.map(\.weekday))
    }

    private func addDay() {
        guard let weekday = StrengthPlanDraftLogic.nextFreeWeekday(draft.sessions) else { return }
        editing = TrainerStrengthDraft(session: StrengthPlanDraftLogic.newSession(objective: draft.objective, weekday: weekday), isNew: true)
    }

    private func apply(_ result: TrainerStrengthResult) {
        switch result {
        case .save(let session):
            if let index = draft.sessions.firstIndex(where: { $0.id == session.id }) {
                draft.sessions[index] = session
            } else {
                draft.sessions.append(session)
            }
        case .remove(let id):
            draft.sessions.removeAll { $0.id == id }
        }
        draft.sessions.sort { $0.weekday < $1.weekday }
        if !draft.startEdited {
            draft.start = StrengthPlanDraftLogic.defaultStart(draft.sessions, today: today)
        }
    }

    private func submit() {
        guard let plan = StrengthPlanDraftLogic.plan(draft) else { return }
        onSave(plan)
        dismiss()
    }
}

struct StrengthPlanFormContent: View {
    @Binding var draft: StrengthPlanDraft
    @Binding var confirmingEnd: Bool
    let today: Day
    let onEditSession: (TrainerStrengthSession) -> Void
    let onAddDay: () -> Void
    let onSubmit: () -> Void
    let onEnd: () -> Void
    @State private var pickingStart = false
    @State private var pickingUntil = false
    @State private var showsObjectives = false

    private typealias C = StrengthPlanUIConstants
    private typealias T = StrengthPlanText

    var body: some View {
        VStack(alignment: .leading, spacing: C.spacing) {
            objectiveGroup
            daysGroup
            validityGroup
            DSLaneGroup(title: T.builderTitle) {
                DSSegmentBar(options: C.builderOrder.map { DSSegmentOption(value: $0, title: T.builderName($0)) }, selection: $draft.builder, neutral: true)
                    .padding(.vertical, DSSpacing.s2)
                Text(T.builderHint).font(.footnote).foregroundStyle(BrandColors.dim).fixedSize(horizontal: false, vertical: true)
            }
            if draft.sessions.contains(where: { $0.place == .home }) {
                StrengthHomeEquipmentCard()
            }
            if let plan = StrengthPlanDraftLogic.plan(draft) {
                Text(T.summarySentence(end: plan.end, planned: plan.plannedCount())).font(.subheadline).foregroundStyle(BrandColors.dim)
                    .padding(.top, DSSpacing.s3)
            }
            Button(draft.isNew ? T.createPlan : T.save, action: onSubmit)
                .buttonStyle(.ds(.primary))
                .disabled(StrengthPlanDraftLogic.plan(draft) == nil)
                .padding(.top, DSSpacing.s1)
            if !draft.isNew {
                Button(T.endPlan, role: .destructive) { confirmingEnd = true }
                    .buttonStyle(.ds(.destructive))
                    .frame(maxWidth: .infinity)
            }
        }
        .alert(T.endConfirmTitle, isPresented: $confirmingEnd) {
            Button(T.endKeep, role: .cancel) {}
            Button(T.endConfirm, role: .destructive, action: onEnd)
        } message: {
            Text(T.endConfirmBody)
        }
    }

    private var objectiveGroup: some View {
        DSLaneGroup(title: T.objectiveTitle, first: true) {
            ForEach(showsObjectives ? C.objectiveOrder : [draft.objective], id: \.self) { option in
                let selected = option == draft.objective
                Button {
                    draft.objective = option
                    withAnimation(.snappy) { showsObjectives = false }
                } label: {
                    DSLane(title: T.objectiveName(option), detail: T.objectiveHint(option)) {
                        if selected { Text(C.selectedMark).font(.subheadline.weight(.bold)).foregroundStyle(BrandColors.text) }
                    }
                    .fontWeight(selected ? .bold : .regular)
                }
                .buttonStyle(.cardLink)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
            if !showsObjectives {
                Button { withAnimation(.snappy) { showsObjectives = true } } label: {
                    DSLane(title: C.objectiveOrder.filter { $0 != draft.objective }.map(T.objectiveName).joined(separator: T.listSeparator), dimmed: true, showsChevron: true)
                }
                .buttonStyle(.cardLink)
            }
        }
    }

    private var daysGroup: some View {
        DSLaneGroup(title: T.daysTitle) {
            if draft.sessions.isEmpty {
                Text(T.warningMark + T.noDays).font(.footnote).foregroundStyle(BrandColors.attentionText)
                    .padding(.vertical, DSSpacing.s2)
            }
            ForEach(draft.sessions) { session in
                Button { onEditSession(session) } label: {
                    HStack(spacing: DSLaneConstants.spacing) {
                        Text(T.dayShort(session.weekday)).font(.subheadline.weight(.semibold)).foregroundStyle(BrandColors.text)
                            .frame(width: C.dayColumnWidth, alignment: .leading)
                        Text(T.sessionLine(session)).font(.subheadline).foregroundStyle(BrandColors.text)
                        Spacer(minLength: DSSpacing.s2)
                        Text(T.minutes(session.minutes)).font(.subheadline.monospacedDigit()).foregroundStyle(BrandColors.dim)
                        CardLinkChevron()
                    }
                    .frame(minHeight: C.rowMinHeight)
                    .padding(.vertical, DSSpacing.s1)
                    .overlay(alignment: .top) { Rectangle().fill(BrandColors.line).frame(height: 1) }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.cardLink)
            }
            if StrengthPlanDraftLogic.nextFreeWeekday(draft.sessions) != nil {
                Button(T.addDay, action: onAddDay).buttonStyle(.ds(.text))
            }
        }
    }

    private var validityGroup: some View {
        DSLaneGroup(title: T.validityTitle) {
            StrengthPlanSegmented(
                options: C.validityOrder, selection: $draft.mode, name: T.validityName,
                isEnabled: { $0 != .untilRace || draft.race != nil }
            )
            .padding(.vertical, DSSpacing.s2)
            switch draft.mode {
            case .weeks:
                DSStepperLane(
                    title: T.durationLabel, value: T.weeks(draft.weeks),
                    canDecrement: draft.weeks > C.weeksRange.lowerBound, canIncrement: draft.weeks < C.weeksRange.upperBound,
                    onDecrement: { draft.weeks -= 1 }, onIncrement: { draft.weeks += 1 }
                )
            case .untilDate:
                dateLane(T.untilLabel, day: draft.untilDate, expanded: $pickingUntil)
                if pickingUntil {
                    picker(selection: $draft.untilDate, from: draft.start)
                }
            case .untilRace:
                DSLane(title: T.raceLabel, detail: nil, value: draft.race.map(T.raceValue) ?? T.noRace, style: .text)
            }
            dateLane(T.startLabel, day: draft.start, expanded: $pickingStart)
            if pickingStart {
                picker(selection: startBinding, from: min(today, draft.start))
            }
            if let plan = StrengthPlanDraftLogic.plan(draft), draft.mode != .untilDate {
                DSLane(title: T.endLabel, value: T.weekdayDate(plan.end), style: .text)
            }
        }
    }

    private func dateLane(_ label: String, day: Day, expanded: Binding<Bool>) -> some View {
        Button { expanded.wrappedValue.toggle() } label: {
            DSLane(title: label) {
                Text(T.weekdayDate(day)).font(.subheadline).foregroundStyle(expanded.wrappedValue ? BrandColors.accent : BrandColors.text)
            }
        }
        .buttonStyle(.cardLink)
    }

    private var startBinding: Binding<Day> {
        Binding {
            draft.start
        } set: { day in
            draft.start = day
            draft.startEdited = true
            if draft.untilDate < day { draft.untilDate = day }
        }
    }

    private func picker(selection: Binding<Day>, from first: Day) -> some View {
        DatePicker(
            "",
            selection: Binding { StrengthPlanDraftLogic.date(selection.wrappedValue) } set: { selection.wrappedValue = Day.today(now: $0) },
            in: StrengthPlanDraftLogic.date(first)...,
            displayedComponents: .date
        )
        .datePickerStyle(.graphical)
        .tint(BrandColors.accent)
        .labelsHidden()
    }
}
