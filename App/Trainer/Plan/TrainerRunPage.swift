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
            Text(T.subtitle).font(.footnote).foregroundStyle(BrandColors.dim)
            if let plan = model.plan {
                TrainerPlanRunCard(summary: TrainerPlanSummary.run(plan, weekIndex: model.currentWeekIndex), ended: model.cycleEnded) { sheet = $0 }
            } else if model.isLoaded {
                TrainerPlanEmptyRunCard { sheet = .newPlan }
            }
            if let plan = model.plan, plan.endedOn == nil {
                section(T.daysSection)
                TrainerPlanDaysCard(structure: plan.structure) { sheet = .days }
                footer(T.daysFooter)
            }
            if app.watchKind?.usesGarmin != false {
                section(T.publishSection)
                TrainerPlanRow(title: T.publishFrom, showsDivider: false) {
                    DatePicker(T.publishFrom, selection: publishTime, displayedComponents: .hourAndMinute)
                        .labelsHidden()
                }
                .brandCard()
                footer(T.publishFooter)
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

    private func section(_ title: String) -> some View {
        DSSectionTitle(title)
            .padding(.top, DSSpacing.sectionTop - 10)
            .padding(.horizontal, DSSpacing.s1)
    }

    private func footer(_ text: String) -> some View {
        Text(text).font(.footnote).foregroundStyle(BrandColors.dim)
            .padding(.horizontal, DSSpacing.s1)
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
