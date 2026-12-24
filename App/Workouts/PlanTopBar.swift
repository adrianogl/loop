import Insights
import SwiftUI

struct PlanTopBar: View {
    let screen: WorkoutsScreen
    let onSelect: (WorkoutsScreen) -> Void
    let onRoute: (TrainerRoute) -> Void

    @Environment(\.horizontalSizeClass) private var sizeClass

    @Environment(\.sidebarPanelShown) private var sidebarPanelShown

    private typealias C = PlanTopBarConstants
    private var clearsCorners: Bool { sidebarPanelShown || UIDevice.current.userInterfaceIdiom == .phone }

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s3) {
            if sizeClass == .regular {
                if clearsCorners { Color.clear.frame(height: C.tapSize) }
                HStack(spacing: DSSpacing.s1) {
                    modes
                    PlanMoreMenu(onRoute: onRoute)
                }
            } else {
                HStack(spacing: DSSpacing.s1) {
                    TabWordmark().padding(.leading, C.wordmarkLeading)
                    Spacer(minLength: 0)
                    NoticeBellButton()
                    PlanMoreMenu(onRoute: onRoute)
                }
                modes
            }
        }
        .padding(.top, sizeClass == .regular ? 0 : C.compactTop)
        .padding(.bottom, DSSpacing.s2)
    }

    private var modes: some View {
        DSSegmentBar(options: C.modes, selection: Binding(get: { screen }, set: onSelect))
    }
}

struct PlanMoreMenu: View {
    let onRoute: (TrainerRoute) -> Void
    @Environment(AppModel.self) private var app
    @State private var sheet: TrainerPlanSheet?
    @State private var confirmsDelete = false
    @State private var confirmsEnd = false

    private typealias C = PlanTopBarConstants
    private var model: TrainerModel { app.trainer }

    var body: some View {
        Menu {
            if let plan = model.plan {
                let summary = TrainerPlanSummary.run(plan)
                if !model.cycleEnded {
                    item(C.editPlan, nil) { sheet = .editPlan }
                    item(C.days, summary.days) { sheet = .days }
                    item(C.long, summary.long) { sheet = .longMode }
                    item(C.zones, summary.zones) { sheet = .zones }
                    item(C.lightWeeks, summary.lightWeeks) { sheet = .lightWeeks }
                    item(C.goal, nil) { onRoute(.goal) }
                }
                links
                item(C.send, nil) { sheet = .send }
                if app.watchKind?.usesGarmin != false {
                    item(C.publish, PlanMenuModel.publishTime(minutes: WeeklyPublishStore().publishMinutes)) { sheet = .publishTime }
                }
                if !model.cycleEnded, let week = model.visibleWeekIndex, let start = plan.weeks.first(where: { $0.index == week })?.start {
                    item(model.isLightWeek(start) ? C.unmarkLight(week) : C.markLight(week), nil) {
                        sheet = .adjust(TrainerAdjustEntry(day: start, chip: .lighterWeek))
                    }
                }
                item(C.history, plan.versions.last.map { C.version($0.number) }) { onRoute(.changes) }
                if model.cycleReview != nil {
                    item(model.cycleEnded ? C.cycle : C.previousCycle, nil) { onRoute(.cycle) }
                }
                previousCycles
                item(C.newPlan, nil) { sheet = .newPlan }
                Section {
                    if !model.cycleEnded {
                        item(TrainerCycleText.endMenu, nil) { confirmsEnd = true }
                    }
                    Button(TrainerText.deleteMenu, role: .destructive) { confirmsDelete = true }
                }
            } else {
                item(C.createPlan, nil) { sheet = .newPlan }
                links
                item(C.send, nil) { sheet = .send }
                previousCycles
            }
        } label: {
            Image(systemName: C.menuSymbol)
                .font(.title3.weight(.medium))
                .foregroundStyle(BrandColors.text)
                .frame(width: C.tapSize, height: C.tapSize)
                .contentShape(Rectangle())
        }
        .accessibilityLabel(C.menuLabel)
        .dsModal(item: $sheet) { TrainerPlanSheetContent(sheet: $0) }
        .dsConfirmation(isPresented: $confirmsDelete, content: TrainerText.deleteConfirmation) {
            Task { await model.deletePlanAndSentWorkouts(client: app.garminAccount.client, appleWatch: app.watchKind == .appleWatch) }
        }
        .dsConfirmation(isPresented: $confirmsEnd, content: TrainerCycleText.endConfirmation(weeks: model.finishedWeekCount)) { Task { await model.endCycle() } }
    }

    @ViewBuilder
    private var links: some View {
        let entries = PlanMenuModel.links(
            strengthPlan: model.strengthPlan, strengthEnded: model.isStrengthPlanEnded,
            strengthSessions: model.strengthSessions, courses: model.courseLibrary
        )
        ForEach(entries, id: \.title) { link in
            item(link.title, link.subtitle) { onRoute(link.route) }
        }
    }

    @ViewBuilder
    private var previousCycles: some View {
        if let link = PlanMenuModel.previousCycles(model.cycleSummaries.count) {
            item(link.title, link.subtitle) { onRoute(link.route) }
        }
    }

    private func item(_ title: String, _ subtitle: String?, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
            if let subtitle { Text(subtitle) }
        }
    }
}
