import Insights
import SwiftUI

struct PlanTopBar: View {
    let screen: WorkoutsScreen
    let onSelect: (WorkoutsScreen) -> Void
    let onRoute: (TrainerRoute) -> Void

    private typealias C = PlanTopBarConstants

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s3) {
            HStack(spacing: DSSpacing.s1) {
                Spacer(minLength: 0)
                NoticeBellButton()
                PlanMoreMenu(onRoute: onRoute)
            }
            DSSegmentBar(options: C.modes, selection: Binding(get: { screen }, set: onSelect))
        }
        .padding(.bottom, DSSpacing.s2)
    }
}

struct PlanMoreMenu: View {
    let onRoute: (TrainerRoute) -> Void
    @Environment(AppModel.self) private var app
    @State private var sheet: TrainerPlanSheet?

    private typealias C = PlanTopBarConstants
    private var model: TrainerModel { app.trainer }

    var body: some View {
        Menu {
            if let plan = model.plan {
                let summary = TrainerPlanSummary.run(plan, weekIndex: model.currentWeekIndex)
                if !model.cycleEnded {
                    item(C.editPlan, nil) { sheet = .editPlan }
                    item(C.days, summary.days) { sheet = .days }
                    item(C.long, summary.long) { sheet = .longMode }
                    item(C.zones, summary.zones) { sheet = .zones }
                    item(C.lightWeeks, summary.lightWeeks) { sheet = .lightWeeks }
                    item(C.goal, nil) { onRoute(.goal) }
                }
                item(C.send, nil) { sheet = .send }
                if !model.cycleEnded, let week = model.currentWeekIndex, let start = plan.weeks.first(where: { $0.index == week })?.start {
                    item(model.isLightWeek(start) ? C.unmarkLight(week) : C.markLight(week), nil) {
                        sheet = .adjust(TrainerAdjustEntry(day: start, chip: .lighterWeek))
                    }
                }
                item(C.history, plan.versions.last.map { C.version($0.number) }) { onRoute(.changes) }
                if model.cycleReview != nil {
                    item(model.cycleEnded ? C.cycle : C.previousCycle, nil) { onRoute(.cycle) }
                }
                item(C.newPlan, nil) { sheet = .newPlan }
            } else {
                item(C.createPlan, nil) { sheet = .newPlan }
                item(C.send, nil) { sheet = .send }
            }
        } label: {
            Image(systemName: C.menuSymbol)
                .font(.title3.weight(.medium))
                .foregroundStyle(BrandColors.text)
                .frame(width: C.tapSize, height: C.tapSize)
                .contentShape(Rectangle())
        }
        .accessibilityLabel(C.menuLabel)
        .sheet(item: $sheet) { TrainerPlanSheetContent(sheet: $0) }
    }

    private func item(_ title: String, _ subtitle: String?, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
            if let subtitle { Text(subtitle) }
        }
    }
}
