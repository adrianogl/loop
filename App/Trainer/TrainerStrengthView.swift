import Insights
import SwiftUI
import LoopCore

struct TrainerStrengthView: View {
    @Environment(AppModel.self) private var app
    @State private var formRequest: StrengthPlanFormRequest?
    @State private var offersClaude = false
    @State private var showsClaudeRequest = false
    @State private var claudePending = false

    private var model: TrainerModel { app.trainer }
    private var sessions: [TrainerStrengthSession] { model.strengthSessions.sorted { $0.weekday < $1.weekday } }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: TrainerStrengthConstants.rowSpacing) {
                if let live = StrengthLiveModel.shared.live {
                    StrengthLiveView(snapshot: live).padding(.bottom, DSSpacing.sectionTop)
                } else if let finished = StrengthLiveModel.shared.finished {
                    StrengthLiveSummaryView(
                        snapshot: finished, summary: StrengthLiveModel.shared.summary(finished),
                        nextDay: WorkoutSender.nextDay(of: finished.session.plan, trainer: model, after: model.currentDay)
                    )
                        .padding(.bottom, DSSpacing.sectionTop)
                } else if let today = WorkoutSender.today(trainer: model, day: model.currentDay) {
                    section(StrengthLiveText.watchSection, first: true)
                    StrengthWatchCard(plan: today) { WorkoutSender.resend(trainer: model, today: model.currentDay) }
                        .padding(.bottom, DSSpacing.sectionTop - TrainerStrengthConstants.rowSpacing)
                }
                if model.showsStrengthMigrationNotice, let plan = model.strengthPlan {
                    StrengthPlanMigrationNotice(
                        text: StrengthPlanText.migration(end: plan.end),
                        onAdjust: {
                            model.dismissStrengthMigrationNotice()
                            formRequest = .edit
                        },
                        onDismiss: { model.dismissStrengthMigrationNotice() }
                    )
                    .padding(.top, 4)
                }
                if offersClaude, model.strengthPlan?.builder == .claude {
                    StrengthPlanClaudeOffer(
                        onAsk: {
                            offersClaude = false
                            showsClaudeRequest = true
                        },
                        onDismiss: { offersClaude = false }
                    )
                }
                section(TrainerStrengthText.weekSection, first: !hasTopCard)
                TrainerStrengthWeekCard(rows: model.strengthWeekRows())
                endedSection
                if !claudePending, !model.isStrengthPlanEnded, model.suggestedStrength() != sessions, sessions.contains(where: { $0.source == .trainer }) {
                    suggestionCard
                }
                TrainerClaudeStrengthPanel(
                    showsActions: sessions.contains(where: { $0.source == .trainer }), layout: .page,
                    onEditPlan: model.strengthPlan != nil && !model.isStrengthPlanEnded ? { formRequest = .edit } : nil,
                    onPendingChange: { claudePending = $0 }
                )
                TrainerStrengthSourcesCard(rows: sourceRows, onPlan: planAction)
                if model.plan == nil {
                    Text(TrainerStrengthText.noPlanNote).font(.footnote).foregroundStyle(BrandColors.dim).padding(.horizontal, 2)
                }
            }
            .padding(.horizontal, BrandConstants.screenPadding)
            .padding(.top, 8)
            .padding(.bottom, 24)
        }
        .overlay(alignment: .bottom) { StrengthLiveToast().animation(.snappy, value: StrengthLiveModel.shared.notice) }
        .background(BrandBackground())
        .navigationBarTitleDisplayMode(.inline)
        .navigationTitle(TrainerText.strengthTitle)
        .sheet(item: $formRequest) { request in
            StrengthPlanFormView(draft: model.strengthPlanDraft(for: request), today: model.currentDay, onSave: { plan in
                Task {
                    await model.saveStrengthPlan(model.resolvedStrengthPlan(plan))
                    offersClaude = plan.builder == .claude
                }
            }, onEnd: {
                Task { await model.endStrengthPlan() }
            })
        }
        .sheet(isPresented: $showsClaudeRequest) { ClaudeRequestSheet(race: model.claudeRaceTarget) }
    }

    private func section(_ title: String, first: Bool = false) -> some View {
        DSSectionTitle(title)
            .padding(.top, first ? 4 : DSSpacing.sectionTop - TrainerStrengthConstants.rowSpacing)
            .padding(.bottom, DSSpacing.sectionBottom - TrainerStrengthConstants.rowSpacing)
    }

    private var suggestionCard: some View {
        let suggested = model.suggestedStrength()
        return TrainerStrengthPendingCard(
            title: TrainerStrengthText.pendingSuggestion,
            summary: TrainerStrengthText.suggestionSummary(suggested.filter { $0.source == .trainer }),
            primary: TrainerStrengthText.useSuggestion,
            onPrimary: { Task { await model.saveStrength(suggested) } }
        ) {
            Image(systemName: TrainerStrengthConstants.suggestionSymbol).foregroundStyle(BrandColors.strength)
        }
    }

    @ViewBuilder
    private var endedSection: some View {
        if let plan = model.strengthPlan, model.isStrengthPlanEnded {
            StrengthPlanEndedNotice(summary: StrengthPlanDraftLogic.endedSummary(plan, done: model.strengthPlanDone(plan)))
            Button(StrengthPlanText.nextPlan) { formRequest = .new(plan.objective) }
                .buttonStyle(.ds(.primary))
            Button(StrengthPlanText.repeatPlan) { Task { await model.repeatStrengthPlan() } }
                .buttonStyle(.ds(.secondary))
        }
    }

    private var hasTopCard: Bool {
        StrengthLiveModel.shared.live != nil || StrengthLiveModel.shared.finished != nil
            || WorkoutSender.today(trainer: model, day: model.currentDay) != nil || model.showsStrengthMigrationNotice || offersClaude
    }

    private var sourceRows: [TrainerStrengthSourceRow] {
        let plan = TrainerStrengthSourceRow(
            title: StrengthPlanText.cardLabel, detail: model.strengthPlan.map(StrengthPlanText.cardTitle),
            value: TrainerStrengthText.planValue(model.strengthPlan, ended: model.isStrengthPlanEnded, today: model.currentDay)
        )
        let mfit = model.mfitStrengthSessions
        guard !mfit.isEmpty else { return [plan] }
        return [plan, TrainerStrengthSourceRow(title: StrengthPlanText.mfitLabel, detail: StrengthPlanText.mfitTitle(mfit), value: TrainerStrengthText.mfitValue(mfit))]
    }

    private var planAction: (() -> Void)? {
        if model.strengthPlan == nil { return { formRequest = .new(.mobility) } }
        if model.isStrengthPlanEnded { return nil }
        return { formRequest = .edit }
    }
}

struct TrainerStrengthSourceChip: View {
    let source: TrainerStrengthSource

    var body: some View {
        DSChip(text: TrainerStrengthText.chipName(source), tone: source == .trainer ? .strength : .fitness)
    }
}

struct TrainerStrengthEditView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var session: TrainerStrengthSession
    let isNew: Bool
    let blockedDays: Set<Int>
    let onResult: (TrainerStrengthResult) -> Void

    init(draft: TrainerStrengthDraft, blockedDays: Set<Int> = [], onResult: @escaping (TrainerStrengthResult) -> Void) {
        _session = State(initialValue: draft.session)
        isNew = draft.isNew
        self.blockedDays = blockedDays
        self.onResult = onResult
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    VStack(alignment: .leading, spacing: 12) {
                        StrengthDayPicker(weekday: $session.weekday, blocked: blockedDays)
                        StrengthFocusChips(selection: $session.group)
                        segmented(TrainerStrengthText.intensityLabel, selection: $session.intensity, options: TrainerStrengthConstants.intensityOrder, name: TrainerStrengthText.intensityName)
                        segmented(TrainerStrengthText.durationLabel, selection: $session.minutes, options: TrainerStrengthConstants.minuteOptions) { String(format: TrainerStrengthText.minutesFormat, $0) }
                        segmented(TrainerStrengthText.placeLabel, selection: $session.place, options: TrainerStrengthConstants.placeOrder, name: TrainerStrengthText.placeName)
                    }
                    .brandCard()
                    Button(TrainerStrengthText.save) {
                        session.legLoad = StrengthSessions.legLoad(group: session.group, intensity: session.intensity)
                        session.name = TrainerStrengthText.focusName(session.group)
                        session.source = .trainer
                        onResult(.save(session))
                        dismiss()
                    }
                    .buttonStyle(.ds(.primary))
                    if !isNew {
                        Button(TrainerStrengthText.remove, role: .destructive) {
                            onResult(.remove(session.id))
                            dismiss()
                        }
                        .buttonStyle(.ds(.secondary))
                    }
                }
                .padding(.horizontal, BrandConstants.screenPadding)
                .padding(.top, 8)
                .padding(.bottom, 24)
            }
            .background(BrandBackground())
            .navigationTitle(isNew ? TrainerText.strengthNewTitle : TrainerText.strengthEditTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(TrainerText.cancel) { dismiss() } }
            }
        }
    }

    private func segmented<Value: Hashable>(_ title: String, selection: Binding<Value>, options: [Value], name: @escaping (Value) -> String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.caption.weight(.bold)).foregroundStyle(BrandColors.dim)
            Picker(title, selection: selection) {
                ForEach(options, id: \.self) { Text(name($0)).tag($0) }
            }
            .pickerStyle(.segmented)
        }
    }
}
