import Insights
import SwiftUI

struct TrainerPlanRunCard: View {
    let summary: TrainerPlanRunSummary
    let ended: Bool
    let courses: String
    let onOpen: (TrainerPlanSheet) -> Void

    private typealias T = TrainerPlanScreenText

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            TrainerPlanCardHeader(label: T.runLabel, info: T.runSource, title: summary.title, support: summary.support)
                .padding(.bottom, TrainerPlanScreenConstants.rowsTop)
            row(T.runDays, summary.days, .editPlan)
            row(T.long, summary.long, .longMode)
            row(T.zones, summary.zones, .zones)
            row(T.lightWeeks, summary.lightWeeks, .lightWeeks)
            row(CourseText.rowTitle, courses, .courses)
            Button { onOpen(ended ? .newPlan : .editPlan) } label: { CardLinkFooter(title: ended ? T.newRun : T.editRun) }
                .buttonStyle(.cardLink)
                .padding(.top, TrainerPlanScreenConstants.cardSpacing)
        }
        .brandCard()
    }

    private func row(_ title: String, _ value: String, _ sheet: TrainerPlanSheet) -> some View {
        Button { onOpen(sheet) } label: { TrainerPlanRow(title: title, value: value, showsChevron: true) }
            .buttonStyle(.plain)
    }
}

struct TrainerPlanEmptyRunCard: View {
    let onCreate: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            DSCardLabel(TrainerPlanScreenText.runLabel)
            Text(TrainerStrengthText.runPlanTitle).font(.headline).foregroundStyle(BrandColors.text)
            Text(TrainerStrengthText.runPlanBody).font(.footnote).foregroundStyle(BrandColors.dim)
            Button(TrainerStrengthText.createRunPlan, action: onCreate)
                .buttonStyle(.ds(.secondary))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .brandCard()
    }
}
