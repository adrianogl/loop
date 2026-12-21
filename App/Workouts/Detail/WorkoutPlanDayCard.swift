import Insights
import LoopCore
import SwiftUI

struct WorkoutPlanDayCard: View {
    let prescription: WorkoutPrescription?
    let bands: [TrainerZoneBand]
    let plan: PlannedBriefing?
    let difficulty: TrainerWorkoutDifficulty?
    let weather: RunWeather?
    var onShowDay: (() -> Void)? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s4) {
            if let prescription { numbers(prescription) }
            if let plan, !plan.comparison.isEmpty {
                PlanComparisonCard(rows: plan.comparison, note: plan.comparisonNote, title: WorkoutDetailConstants.sectionPlan, showsLabel: false)
            }
            if let difficulty {
                TrainerDifficultyDoneBlock(difficulty: difficulty, weather: weather)
            }
            if let prescription {
                let workout = prescription.workout
                if !workout.steps.isEmpty {
                    TrainerShapeChart(bars: TrainerText.shapeBars(workout.steps, in: workout))
                    TrainerStepList(rows: TrainerText.stepRows(workout), bands: bands)
                }
                if let rationale = prescription.rationale {
                    why(rationale, method: prescription.methodLine)
                }
                DSLaneGroup { dayLink(prescription.iso) }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private func dayLink(_ iso: String) -> some View {
        if let onShowDay {
            Button(action: onShowDay) { DSLaneLink(title: WorkoutPrescriptionText.dayLink) }
                .buttonStyle(.cardLink)
        } else {
            NavigationLink { TrainerDayView(iso: iso) } label: {
                DSLaneLink(title: WorkoutPrescriptionText.dayLink)
            }
            .buttonStyle(.cardLink)
        }
    }

    private func numbers(_ prescription: WorkoutPrescription) -> some View {
        DSLaneGroup {
            ForEach(prescription.numbers) { item in
                DSLane(title: item.label, value: item.value)
            }
        }
    }

    private func why(_ rationale: String, method: String?) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(WorkoutPrescriptionText.whyLabel).font(.footnote).foregroundStyle(BrandColors.dim)
            Text(rationale).font(.footnote).foregroundStyle(BrandColors.text)
            if let method {
                Text(method).font(.footnote.weight(.semibold)).foregroundStyle(BrandColors.dim)
            }
        }
    }
}
