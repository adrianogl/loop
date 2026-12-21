import Insights
import SwiftUI

struct WorkoutPrescriptionCard: View {
    let prescription: WorkoutPrescription
    let bands: [TrainerZoneBand]
    var onShowDay: (() -> Void)? = nil

    var body: some View {
        let workout = prescription.workout
        VStack(alignment: .leading, spacing: 12) {
            numbers
            if !workout.steps.isEmpty {
                TrainerShapeChart(bars: TrainerText.shapeBars(workout.steps, in: workout))
                TrainerStepList(rows: TrainerText.stepRows(workout), bands: bands)
            }
            if let rationale = prescription.rationale {
                why(rationale)
            }
            DSLaneGroup { dayLink }
        }
    }

    @ViewBuilder
    private var dayLink: some View {
        if let onShowDay {
            Button(action: onShowDay) { DSLaneLink(title: WorkoutPrescriptionText.dayLink) }
                .buttonStyle(.cardLink)
        } else {
            NavigationLink { TrainerDayView(iso: prescription.iso) } label: {
                DSLaneLink(title: WorkoutPrescriptionText.dayLink)
            }
            .buttonStyle(.cardLink)
        }
    }

    private var numbers: some View {
        DSLaneGroup {
            ForEach(prescription.numbers) { item in
                DSLane(title: item.label, value: item.value)
            }
        }
    }

    private func why(_ rationale: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(WorkoutPrescriptionText.whyLabel).font(.footnote).foregroundStyle(BrandColors.dim)
            Text(rationale).font(.footnote).foregroundStyle(BrandColors.text)
            if let method = prescription.methodLine {
                Text(method).font(.footnote.weight(.semibold)).foregroundStyle(BrandColors.dim)
            }
        }
    }
}
