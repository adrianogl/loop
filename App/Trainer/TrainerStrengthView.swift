import Insights
import SwiftUI
import TrainingCore

struct TrainerStrengthView: View {
    @Environment(AppModel.self) private var app
    @State private var formRequest: StrengthPlanFormRequest?
    @State private var offersClaude = false
    @State private var showsClaudeRequest = false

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
                planSection
                if !model.isStrengthPlanEnded, model.suggestedStrength() != sessions, sessions.contains(where: { $0.source == .trainer }) {
                    suggestionCard
                }
                if sessions.contains(where: { $0.source == .trainer }) {
                    section(ClaudeText.source)
                }
                TrainerClaudeStrengthPanel(showsActions: sessions.contains(where: { $0.source == .trainer }))
                if sessions.contains(where: { $0.source == .mfit }) {
                    Text(TrainerStrengthText.mfitReadOnly).font(.footnote).foregroundStyle(BrandColors.dim).padding(.horizontal, 2)
                }
                if model.plan == nil {
                    section(TrainerStrengthText.upcomingTitle)
                    upcomingCard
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

    private var upcomingCard: some View {
        let days = (0..<TrainerSendConstants.windowDays).map { model.currentDay.adding(days: $0) }
        let entries = days.flatMap { day in model.trainerSessions(on: day).map { (day: day, session: $0) } }
        return VStack(alignment: .leading, spacing: 4) {
            if entries.isEmpty {
                Text(TrainerStrengthText.upcomingEmpty).font(.footnote).foregroundStyle(BrandColors.dim)
            }
            ForEach(entries, id: \.session.id) { entry in
                NavigationLink(value: TrainerRoute.strengthDay(entry.day.iso, entry.session.id)) {
                    HStack(spacing: 10) {
                        Text(TrainerText.weekdayName(entry.day.weekStart.days(until: entry.day)))
                            .font(.caption.weight(.bold)).foregroundStyle(BrandColors.text)
                            .frame(width: TrainerConstants.dayDateWidth, alignment: .leading)
                        if let workout = model.strengthWorkout(sessionId: entry.session.id, day: entry.day) {
                            VStack(alignment: .leading, spacing: 1) {
                                Text(TrainerStrengthText.focusName(workout.group)).font(.subheadline.weight(.semibold)).foregroundStyle(BrandColors.text)
                                Text(TrainerStrengthText.meta(workout)).font(.caption).foregroundStyle(BrandColors.dim)
                            }
                        }
                        Spacer(minLength: 6)
                        if model.isClaudeDay(entry.day) { ClaudeSourceChip() }
                        CardLinkChevron()
                    }
                    .padding(.vertical, 6)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.cardLink)
            }
        }
        .brandCard()
    }

    private func section(_ title: String, first: Bool = false) -> some View {
        DSSectionTitle(title)
            .padding(.top, first ? 4 : DSSpacing.sectionTop - TrainerStrengthConstants.rowSpacing)
            .padding(.bottom, DSSpacing.sectionBottom - TrainerStrengthConstants.rowSpacing)
    }

    private var suggestionCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(TrainerStrengthText.suggestionTitle, systemImage: TrainerStrengthConstants.suggestionSymbol)
                .font(.footnote.weight(.bold))
                .foregroundStyle(BrandColors.strength)
            ForEach(model.suggestedStrength().filter { $0.source == .trainer }) { session in
                Text("\(TrainerText.weekdayName(session.weekday - 1)) · \(TrainerStrengthText.focusName(session.group)) · \(TrainerStrengthText.caption(session))")
                    .font(.footnote)
                    .foregroundStyle(BrandColors.text)
            }
            Button(TrainerStrengthText.useSuggestion) {
                Task { await model.saveStrength(model.suggestedStrength()) }
            }
            .buttonStyle(.ds(.secondary))
        }
        .padding(TrainerStrengthConstants.bannerPadding)
        .background(BrandColors.strengthGlow, in: RoundedRectangle(cornerRadius: TrainerStrengthConstants.bannerCorner, style: .continuous))
    }

    @ViewBuilder
    private var planSection: some View {
        let today = model.currentDay
        if let plan = model.strengthPlan, model.isStrengthPlanEnded {
            StrengthPlanEndedNotice(summary: StrengthPlanDraftLogic.endedSummary(plan, done: model.strengthPlanDone(plan)))
                .padding(.top, 4)
            mfitCard(ended: true)
            Button(StrengthPlanText.nextPlan) { formRequest = .new(plan.objective) }
                .buttonStyle(.ds(.primary))
            Button(StrengthPlanText.repeatPlan) { Task { await model.repeatStrengthPlan() } }
                .buttonStyle(.ds(.secondary))
        } else if let plan = model.strengthPlan {
            StrengthPlanCard(summary: StrengthPlanDraftLogic.cardSummary(plan, done: model.strengthPlanDone(plan), today: today)) {
                formRequest = .edit
            }
            .padding(.top, 4)
            mfitCard(ended: false)
        } else {
            mfitCard(ended: false)
            Button(StrengthPlanText.newPlan) { formRequest = .new(.mobility) }
                .buttonStyle(.ds(.secondary))
                .padding(.top, 4)
        }
    }

    @ViewBuilder
    private func mfitCard(ended: Bool) -> some View {
        if let summary = StrengthPlanDraftLogic.mfitSummary(model.mfitStrengthSessions, ended: ended) {
            StrengthMFITCard(summary: summary)
        }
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
