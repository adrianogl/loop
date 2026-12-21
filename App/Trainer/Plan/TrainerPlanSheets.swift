import Insights
import LoopCore
import SwiftUI

struct TrainerPlanSheetContent: View {
    @Environment(AppModel.self) private var app
    let sheet: TrainerPlanSheet

    private var model: TrainerModel { app.trainer }

    var body: some View {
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
        case .days: TrainerPlanDaysSheet()
        case .adjust(let entry): TrainerAdjustView(entry: entry)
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
            Text(T.lightWeeksIntro).font(.subheadline).foregroundStyle(BrandColors.dim)
            DSLaneGroup {
                ForEach(model.weekCells.filter { !$0.isRace }) { cell in
                    if let start = cell.start, !cell.isPast {
                        Button { pending = start } label: { lane(cell) }
                            .buttonStyle(.cardLink)
                    } else {
                        lane(cell)
                    }
                }
            }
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

    private func lane(_ cell: TrainerWeekCell) -> some View {
        DSLane(title: TrainerWeeksText.title(cell), detail: cell.isPast ? T.doneLabel : nil, dimmed: cell.isPast) {
            HStack(spacing: DSSpacing.s2) {
                Text(cell.kilometers).font(BrandFonts.number(DSLaneConstants.valueSize)).foregroundStyle(cell.isPast ? BrandColors.dim : BrandColors.text)
                Text(cell.isLight ? T.lightLabel : (cell.isCurrent ? T.nowLabel : TrainerPlanPageText.dash))
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(cell.isCurrent && !cell.isLight ? BrandColors.accent : (cell.isLight ? BrandColors.text : BrandColors.dim))
                    .frame(minWidth: TrainerWeeksConstants.statusWidth, alignment: .trailing)
            }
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
                .buttonStyle(.ds(.text))
        }
        .sheet(isPresented: $showsEdit) { TrainerNewPlanView(isEditing: true) }
    }
}
