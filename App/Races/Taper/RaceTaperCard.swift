import SwiftUI

struct RaceTaperCard: View {
    let plan: TaperPlan

    private typealias C = RaceTaperConstants

    var body: some View {
        DSLaneGroup(title: RacesConstants.taperSection, first: true) {
            ForEach(Array(plan.weeks.enumerated()), id: \.offset) { index, week in
                DSLane(title: week.isRaceWeek ? C.raceWeekTitle : String(format: C.weekFormat, index + 1, plan.weeks.count), value: weekValue(week))
            }
            Text(plan.advice).font(.subheadline).foregroundStyle(BrandColors.text)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.vertical, DSSpacing.s2)
            Text(String(format: C.baseFormat, TodayText.decimal(plan.baseKm, fractionDigits: 0))).font(.caption).foregroundStyle(BrandColors.dim)
                .padding(.bottom, DSSpacing.s2)
            if let best = plan.best {
                let delta = RacesText.signedClock(best.deltaToGoal, minus: 0) ?? ""
                Text(best.reduction < C.keptThreshold
                    ? String(format: C.bestKeptFormat, best.name, delta)
                    : String(format: C.bestFormat, best.name, Int((best.reduction * 100).rounded()), delta))
                    .font(.caption).foregroundStyle(BrandColors.dim).fixedSize(horizontal: false, vertical: true)
                    .padding(.bottom, DSSpacing.s2)
            }
        }
    }

    private func weekValue(_ week: TaperWeek) -> String {
        let done = TodayText.decimal(week.doneKm, fractionDigits: 0)
        guard let target = week.targetKm else { return String(format: C.doneFormat, done) }
        return String(format: C.doneOfTargetFormat, done, TodayText.decimal(target, fractionDigits: 0))
    }
}
