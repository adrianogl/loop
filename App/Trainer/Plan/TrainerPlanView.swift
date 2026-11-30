import Insights
import TrainingCore
import SwiftUI

struct TrainerPlanView: View {
    @Environment(AppModel.self) private var app
    @State private var sheet: TrainerPlanSheet?
    @State private var confirmsDelete = false
    @State private var confirmsEnd = false
    @State private var watchRevision = 0

    private typealias T = TrainerPlanScreenText
    private var model: TrainerModel { app.trainer }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                DSScreenHeader(title: TrainerText.planTitle)
                Text(T.subtitle).font(.footnote).foregroundStyle(BrandColors.dim)
                if let plan = model.plan {
                    TrainerPlanRunCard(summary: TrainerPlanSummary.run(plan, weekIndex: model.currentWeekIndex), ended: model.cycleEnded) { sheet = $0 }
                } else if model.isLoaded {
                    TrainerPlanEmptyRunCard { sheet = .newPlan }
                }
                TrainerPlanStrengthCard { sheet = $0 }
                TrainerPlanWatchCard { sheet = $0 }
                    .id(watchRevision)
                TrainerPlanHistoryCard()
                if model.plan != nil {
                    VStack(alignment: .leading, spacing: 0) {
                        Button { sheet = .request } label: { TrainerPlanRow(title: TrainerText.askButton, value: nil, showsChevron: true, showsDivider: false) }
                            .buttonStyle(.plain)
                    }
                    .brandCard()
                    AskIntelligenceButton(title: TrainerChatConstants.ask, secondary: true) { sheet = .chat }
                }
            }
            .padding(.horizontal, BrandConstants.screenPadding)
            .padding(.top, 8)
            .padding(.bottom, 24)
        }
        .background(BrandBackground())
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if model.plan != nil {
                ToolbarItem(placement: .primaryAction) {
                    Menu {
                        if !model.cycleEnded {
                            Button(TrainerCycleText.endMenu) { confirmsEnd = true }
                        }
                        Button(TrainerText.deleteMenu, role: .destructive) { confirmsDelete = true }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                    }
                }
            }
        }
        .confirmationDialog(TrainerText.deleteTitle, isPresented: $confirmsDelete, titleVisibility: .visible) {
            Button(TrainerText.deleteConfirm, role: .destructive) {
                Task { await model.deletePlanAndSentWorkouts(client: app.garminAccount.client, appleWatch: app.watchKind == .appleWatch) }
            }
            Button(TrainerText.cancel, role: .cancel) {}
        } message: {
            Text(TrainerText.deleteMessage)
        }
        .confirmationDialog(TrainerCycleText.endTitle, isPresented: $confirmsEnd, titleVisibility: .visible) {
            Button(TrainerCycleText.endConfirm, role: .destructive) { Task { await model.endCycle() } }
            Button(TrainerText.cancel, role: .cancel) {}
        } message: {
            Text(TrainerCycleText.endMessage(weeks: model.finishedWeekCount))
        }
        .sheet(item: $sheet, onDismiss: { watchRevision += 1 }) { content(for: $0) }
    }

    @ViewBuilder
    private func content(for sheet: TrainerPlanSheet) -> some View {
        switch sheet {
        case .newPlan: TrainerNewPlanView()
        case .editPlan: TrainerNewPlanView(isEditing: true)
        case .longMode:
            TrainerPlanSheetFrame(title: TrainerText.longModeTitle) {
                TrainerLongModeCard(mode: model.plan?.longMode ?? .continuous, suggestion: model.longSuggestion) { mode in
                    Task { await model.setLongMode(mode) }
                }
            }
        case .zones: TrainerPlanZonesSheet()
        case .lightWeeks: TrainerPlanLightWeeksSheet()
        case .send: TrainerSendSheet()
        case .request: TrainerRequestView()
        case .chat: TrainerChatSheet()
        case .pain: TrainerPainSheet()
        case .strengthForm(let request):
            StrengthPlanFormView(draft: model.strengthPlanDraft(for: request), today: model.currentDay, onSave: { plan in
                Task { await model.saveStrengthPlan(model.resolvedStrengthPlan(plan)) }
            }, onEnd: {
                Task { await model.endStrengthPlan() }
            })
        }
    }
}

struct TrainerPlanLightWeeksSheet: View {
    @Environment(AppModel.self) private var app
    @State private var pending: Day?

    private typealias T = TrainerPlanScreenText
    private var model: TrainerModel { app.trainer }

    var body: some View {
        TrainerPlanSheetFrame(title: TrainerText.lightWeeksTitle) {
            Text(TrainerText.lightWeeksHint).font(.footnote).foregroundStyle(BrandColors.dim)
            TrainerWeekStrip(cells: model.weekCells, onToggleLight: { pending = $0 }, onSelect: { pending = $0 })
                .brandCard()
        }
        .confirmationDialog(confirmTitle, isPresented: Binding(get: { pending != nil }, set: { if !$0 { pending = nil } }), titleVisibility: .visible) {
            if let start = pending {
                Button(model.isLightWeek(start) ? T.unmarkLight : T.markLight) {
                    Task { await model.toggleLightWeek(start) }
                }
            }
            Button(TrainerText.cancel, role: .cancel) {}
        } message: {
            Text(T.lightWeekMessage)
        }
    }

    private var confirmTitle: String {
        guard let start = pending else { return "" }
        let index = model.plan?.weeks.first { $0.start == start }?.index
        return T.lightWeekQuestion(index: index, marking: !model.isLightWeek(start))
    }
}

struct TrainerPlanZonesSheet: View {
    @Environment(AppModel.self) private var app
    @State private var trend: TrainerZoneTrend?
    @State private var showsEdit = false

    private var model: TrainerModel { app.trainer }

    var body: some View {
        TrainerPlanSheetFrame(title: TrainerPlanScreenText.zones) {
            TrainerZoneGuideCard(
                trend: trend, hasHeartRate: model.planZones.bands.contains { $0.heartRateLow != nil || $0.heartRateHigh != nil }
            )
            .task(id: model.zoneTrendKey) { trend = await model.zoneTrend() }
            Button(TrainerPlanScreenText.editPaces) { showsEdit = true }
                .buttonStyle(.ds(.secondary))
        }
        .sheet(isPresented: $showsEdit) { TrainerNewPlanView(isEditing: true) }
    }
}
