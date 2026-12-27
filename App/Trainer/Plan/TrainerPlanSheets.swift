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
        case .publishTime: TrainerPlanSheetFrame(title: TrainerPlanScreenText.publishSection) { TrainerPublishTimeLanes() }
        case .adjust(let entry): TrainerAdjustView(entry: entry)
        case .strengthForm(let request):
            StrengthPlanFormView(draft: model.strengthPlanDraft(for: request), today: model.currentDay, structure: model.strengthWeekStructure(), raceDay: model.runRaceDay, onSave: { plan in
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
    @State private var undo: DSUndoItem?

    private typealias T = TrainerPlanScreenText
    private var model: TrainerModel { app.trainer }

    var body: some View {
        TrainerPlanSheetFrame(title: TrainerText.lightWeeksTitle) {
            Text(T.lightWeeksIntro).font(.subheadline).foregroundStyle(BrandColors.dim)
            DSLaneGroup {
                ForEach(model.weekCells.filter { !$0.isRace }) { cell in
                    if let start = cell.start, !cell.isPast {
                        Button { toggle(start) } label: { lane(cell, isLight: isLight(cell)) }
                            .buttonStyle(.cardLink)
                            .disabled(pending != nil && pending != start)
                    } else {
                        lane(cell, isLight: cell.isLight)
                    }
                }
            }
        }
        .dsUndoBar($undo)
    }

    private func isLight(_ cell: TrainerWeekCell) -> Bool {
        guard let start = cell.start, start == pending else { return cell.isLight }
        return !cell.isLight
    }

    private func toggle(_ start: Day) {
        if pending == start {
            undo?.undo()
            undo = nil
            return
        }
        let marking = !model.isLightWeek(start)
        let index = model.plan?.weeks.first { $0.start == start }?.number
        pending = start
        undo = DSUndoItem(
            text: T.lightWeekDone(index: index, marking: marking),
            undo: { pending = nil },
            commit: {
                Task {
                    await model.toggleLightWeek(start)
                    if pending == start { pending = nil }
                }
            }
        )
    }

    private func lane(_ cell: TrainerWeekCell, isLight: Bool) -> some View {
        DSLane(title: TrainerWeeksText.title(cell), detail: cell.isPast ? T.doneLabel : nil, dimmed: cell.isPast) {
            HStack(spacing: DSSpacing.s2) {
                Text(model.isHiddenWeek(cell) ? "" : cell.kilometers).font(BrandFonts.number(DSLaneConstants.valueSize)).foregroundStyle(cell.isPast ? BrandColors.dim : BrandColors.text)
                Text(isLight ? T.lightLabel : (cell.isCurrent ? T.nowLabel : TrainerPlanPageText.dash))
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(cell.isCurrent && !isLight ? BrandColors.accent : (isLight ? BrandColors.text : BrandColors.dim))
                    .frame(minWidth: TrainerWeeksConstants.statusWidth, alignment: .trailing)
            }
        }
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
                .dsModal(isPresented: $showsEdit) { TrainerNewPlanView(isEditing: true) }
        }
    }
}
