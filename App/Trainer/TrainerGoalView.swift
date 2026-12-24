import Insights
import SwiftUI
import LoopCore
import WorkoutAnalysis

struct TrainerGoalView: View {
    @Environment(AppModel.self) private var app
    @State private var sheet: TrainerPlanSheet?

    private typealias T = TrainerGoalText

    var body: some View {
        let model = app.trainer
        ScrollView {
            if let plan = model.plan {
                VStack(alignment: .leading, spacing: DSSpacing.s4) {
                    if let needed = TrainerEngine.requiredThreshold(target: plan.target) {
                        VStack(alignment: .leading, spacing: DSSpacing.s2) {
                            Text(T.thresholdCaption).font(.footnote).foregroundStyle(BrandColors.dim)
                            Text(T.thresholds(current: plan.paces.threshold, needed: needed))
                                .font(BrandFonts.number(TrainerGoalConstants.numberSize))
                                .foregroundStyle(BrandColors.text)
                                .lineLimit(1)
                                .minimumScaleFactor(TrainerGoalConstants.scale)
                            let tone: DSStateTone = plan.paces.threshold > needed ? .attention : .good
                            Text(tone.mark + DSStateBadgeConstants.separator + T.sentence(plan: plan, needed: needed))
                                .font(.subheadline)
                                .foregroundStyle(tone.color)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    DSLaneGroup {
                        DSLane(title: T.goal, value: TrainerText.targetTitle(plan.target), style: .text)
                        if let progress = TrainerText.weekProgress(index: model.visibleWeekIndex, total: plan.weeks.count) {
                            DSLane(title: T.week, value: TrainerPlanPageText.capitalized(progress), style: .text)
                        }
                        if let phase = model.weekCells.first(where: \.isCurrent)?.phase.flatMap(TrainerText.phaseName) {
                            DSLane(title: T.phase, value: phase, style: .text)
                        }
                        Text(TrainerText.goalCaption(plan: plan, weeks: model.weeksToTarget))
                            .font(.caption).foregroundStyle(BrandColors.dim)
                            .padding(.vertical, DSSpacing.s2)
                        Button { sheet = .zones } label: { DSLane(title: T.zones, showsChevron: true) }
                            .buttonStyle(.cardLink)
                    }
                    Button(T.change) { sheet = .editPlan }
                        .buttonStyle(.ds(.text))
                }
                .padding(.horizontal, BrandConstants.screenPadding)
                .padding(.top, DSSpacing.s2)
                .padding(.bottom, DSSpacing.s6)
            }
        }
        .background(BrandBackground())
        .navigationTitle(TrainerUpNextConstants.goalTitle)
        .navigationBarTitleDisplayMode(.inline)
        .dsModal(item: $sheet) { TrainerPlanSheetContent(sheet: $0) }
    }
}
