import Insights
import LoopCore
import SwiftUI

struct TrainerNextPlanSection: View {
    @Environment(AppModel.self) private var app
    @State private var changesDate = false
    @State private var confirmsNow = false

    private typealias T = TrainerNextPlanText
    private var model: TrainerModel { app.trainer }

    var body: some View {
        if let plan = model.plan, let next = plan.next {
            VStack(alignment: .leading, spacing: DSSpacing.s3) {
                VStack(alignment: .leading, spacing: DSSpacing.s1) {
                    Text(T.title(next)).font(.headline).foregroundStyle(BrandColors.text)
                    Text(T.subtitle(next)).font(.subheadline).foregroundStyle(BrandColors.dim)
                }
                if model.runningPlan != nil {
                    DSLaneGroup { DSLane(title: T.until(next), value: T.keeps(plan), style: .text) }
                }
                HStack(spacing: DSSpacing.s2) {
                    Button(T.changeDate) { changesDate = true }.buttonStyle(.ds(.secondary))
                    Button(T.startNow) { confirmsNow = true }.buttonStyle(.ds(.secondary))
                }
                Button(T.undo(plan)) { model.cancelNextPlan() }
                    .buttonStyle(.ds(.text))
                    .frame(maxWidth: .infinity)
            }
            .brandCard()
            .disabled(model.isWorking)
            .dsModal(isPresented: $changesDate) { TrainerNextPlanDateView(next: next) }
            .dsConfirmation(isPresented: $confirmsNow, content: T.startNowConfirmation(next)) { Task { await model.startNextPlanNow() } }
        }
    }
}

struct TrainerNextPlanDateView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dsCloseModal) private var closeModal
    let next: TrainerNextPlan
    @State private var date: Date

    private typealias T = TrainerNextPlanText
    private var model: TrainerModel { app.trainer }

    init(next: TrainerNextPlan) {
        self.next = next
        _date = State(initialValue: TrainerStartDates.date(next.start))
    }

    var body: some View {
        let start = Day.today(now: date)
        var moved = next
        moved.start = start
        return TrainerPlanSheetFrame(title: T.changeDate) {
            DSLaneGroup {
                DSLaneDate(title: TrainerCyclePlanText.startDate, selection: $date, bounds: TrainerStartDates.bounds(from: model.currentDay.adding(days: 1), before: next.target.date))
                    .environment(\.locale, TrainerConstants.locale)
            }
            Text(next.target.cycle.map { TrainerCyclePlanText.startNote(start: start, firstWeek: moved.firstWeek, weeks: $0.weeks) } ?? TrainerCyclePlanText.startNote(start))
                .font(.footnote).foregroundStyle(BrandColors.dim).fixedSize(horizontal: false, vertical: true)
            Button(T.save) {
                model.moveNextPlan(to: start)
                closeModal()
            }
            .buttonStyle(.ds(.primary))
        }
    }
}
