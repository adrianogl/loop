import Insights
import SwiftUI

struct TrainerPlanSettingsPage: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    @State private var sheet: TrainerPlanSheet?
    @State private var confirmsDelete = false
    @State private var confirmsEnd = false

    private typealias C = PlanTopBarConstants
    private var model: TrainerModel { app.trainer }

    var body: some View {
        TrainerPlanPageFrame(title: C.settings) {
            if let plan = model.plan, !model.cycleEnded { run(plan) }
            other
            if model.plan != nil { ending }
        }
        .task { if !model.isLoaded { await model.load() } }
        .dsModal(item: $sheet) { TrainerPlanSheetContent(sheet: $0) }
        .dsConfirmation(isPresented: $confirmsDelete, content: TrainerText.deleteConfirmation) {
            dismiss()
            Task { await model.deletePlanAndSentWorkouts(client: app.garminAccount.client, appleWatch: app.watchKind == .appleWatch) }
        }
        .dsConfirmation(isPresented: $confirmsEnd, content: TrainerCycleText.endConfirmation(weeks: model.finishedWeekCount)) {
            dismiss()
            Task { await model.endCycle() }
        }
    }

    private func run(_ plan: TrainerPlan) -> some View {
        let summary = TrainerPlanSummary.run(plan)
        return DSLaneGroup(title: C.runGroup, first: true) {
            lane(C.editPlan) { sheet = .editPlan }
            lane(C.days, PlanMenuModel.days(plan)) { sheet = .days }
            lane(C.long, summary.long) { sheet = .longMode }
            lane(C.zones, summary.zones) { sheet = .zones }
            lane(C.lightWeeks, summary.lightWeeks) { sheet = .lightWeeks }
        }
    }

    private var other: some View {
        let links = PlanMenuModel.links(
            strengthPlan: model.strengthPlan, strengthEnded: model.isStrengthPlanEnded,
            strengthSessions: model.strengthSessions, courses: model.courseLibrary
        )
        return DSLaneGroup(title: C.otherGroup, first: model.plan == nil || model.cycleEnded) {
            ForEach(links, id: \.title) { link in
                NavigationLink(value: link.route) { DSLane(title: link.title, detail: link.subtitle, showsChevron: true) }
                    .buttonStyle(.cardLink)
            }
            if model.plan != nil, app.watchKind?.usesGarmin != false {
                lane(C.publish, PlanMenuModel.publishTime(minutes: WeeklyPublishStore().publishMinutes)) { sheet = .publishTime }
            }
        }
    }

    private var ending: some View {
        DSLaneGroup(title: C.endGroup) {
            if !model.cycleEnded {
                lane(TrainerCycleText.endMenu) { confirmsEnd = true }
            }
            Button { confirmsDelete = true } label: {
                DSLane(title: TrainerText.deleteMenu, showsChevron: true, tint: BrandColors.danger) { EmptyView() }
            }
            .buttonStyle(.cardLink)
        }
    }

    private func lane(_ title: String, _ value: String = "", action: @escaping () -> Void) -> some View {
        Button(action: action) {
            DSLane(title: title, value: value, color: BrandColors.dim, style: .text, showsChevron: true)
        }
        .buttonStyle(.cardLink)
    }
}
