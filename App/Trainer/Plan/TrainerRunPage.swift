import Insights
import SwiftUI

struct TrainerRunPage: View {
    @Environment(AppModel.self) private var app
    @State private var sheet: TrainerPlanSheet?
    @State private var confirmsDelete = false
    @State private var confirmsEnd = false
    @State private var publishMinutes = WeeklyPublishStore().publishMinutes

    private typealias T = TrainerPlanScreenText
    private var model: TrainerModel { app.trainer }

    var body: some View {
        TrainerPlanPageFrame(title: MoreText.run) {
            if let plan = model.plan {
                planLanes(TrainerPlanSummary.run(plan, weekIndex: model.currentWeekIndex))
                if plan.endedOn == nil {
                    DSLaneGroup(title: T.daysSection) {
                        TrainerPlanDaysStrip(structure: plan.structure) { sheet = .days }
                    }
                }
            } else if model.isLoaded {
                DSLaneGroup(title: T.planGroup, first: true) {
                    DSLane(title: TrainerStrengthText.runPlanTitle, value: T.noPlan, color: BrandColors.dim, style: .text)
                }
                Text(TrainerStrengthText.runPlanBody).font(.subheadline).foregroundStyle(BrandColors.text)
                Button(TrainerStrengthText.createRunPlan) { sheet = .newPlan }
                    .buttonStyle(.ds(.primary))
            }
            if app.watchKind?.usesGarmin != false {
                DSLaneGroup(title: T.publishSection) {
                    DSLane(title: T.publishFrom) {
                        DatePicker(T.publishFrom, selection: publishTime, displayedComponents: .hourAndMinute)
                            .labelsHidden()
                            .tint(BrandColors.text)
                            .dsLaneControlAlignment()
                    }
                }
                footer(T.publishFooter)
            }
            if model.plan != nil {
                Button(model.cycleEnded ? T.newRun : T.editRun) { sheet = model.cycleEnded ? .newPlan : .editPlan }
                    .buttonStyle(.ds(.primary))
                    .padding(.top, DSSpacing.s2)
                footer(T.subtitle)
            }
        }
        .toolbar {
            if model.plan != nil {
                ToolbarItem(placement: .primaryAction) {
                    Menu {
                        if !model.cycleEnded {
                            Button(TrainerCycleText.endMenu) { confirmsEnd = true }
                        }
                        Button(TrainerText.deleteMenu, role: .destructive) { confirmsDelete = true }
                    } label: {
                        Image(systemName: TrainerPlanScreenConstants.menuSymbol)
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
        .sheet(item: $sheet) { TrainerPlanSheetContent(sheet: $0) }
        .task { if !model.isLoaded { await model.load() } }
    }

    @ViewBuilder
    private func planLanes(_ summary: TrainerPlanRunSummary) -> some View {
        DSLaneGroup(title: T.planGroup, first: true) {
            DSLane(title: T.goalRow, value: summary.title, style: .text)
            if let support = summary.support {
                DSLane(title: T.weekRow, value: support, color: BrandColors.dim, style: .text)
            }
        }
        DSLaneGroup(title: T.buildGroup) {
            row(T.runDays, summary.days, .editPlan)
            row(T.long, summary.long, .longMode)
            row(T.zones, summary.zones, .zones)
            row(T.lightWeeks, summary.lightWeeks, .lightWeeks)
        }
    }

    private func row(_ title: String, _ value: String, _ target: TrainerPlanSheet) -> some View {
        Button { sheet = target } label: {
            DSLane(title: title, value: value, color: BrandColors.dim, style: .text, showsChevron: true)
        }
        .buttonStyle(.plain)
    }

    private func footer(_ text: String) -> some View {
        Text(text).font(.footnote).foregroundStyle(BrandColors.dim)
    }

    private var publishTime: Binding<Date> {
        Binding {
            Calendar.current.date(byAdding: .minute, value: publishMinutes, to: Calendar.current.startOfDay(for: .now)) ?? .now
        } set: { date in
            let components = Calendar.current.dateComponents([.hour, .minute], from: date)
            let minutes = (components.hour ?? 0) * WeeklyPublishConstants.minutesPerHour + (components.minute ?? 0)
            WeeklyPublishStore(defaults: model.defaults).setPublishMinutes(minutes)
            publishMinutes = minutes
            app.remoteSync.scheduleSync()
        }
    }
}
