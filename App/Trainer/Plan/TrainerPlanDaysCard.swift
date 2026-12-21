import Insights
import SwiftUI
import LoopCore

struct TrainerPlanDaysSheet: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    @State private var preference = TrainerDayPreference.standard
    @State private var structure: [Int: TrainerDayKind] = [:]
    @State private var strength: [TrainerStrengthSession] = []
    @State private var loaded = false

    private typealias T = TrainerPlanScreenText
    private var model: TrainerModel { app.trainer }

    var body: some View {
        NavigationStack {
            TrainerPlanPageFrame(title: T.daysTitle) {
                if loaded, let plan = model.plan { cards(plan) }
                Text(T.daysValidity).font(.footnote).foregroundStyle(BrandColors.dim)
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(TrainerText.cancel) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(TrainerText.save) { save() }.disabled(!changed || model.isWorking)
                }
            }
        }
        .task { prefill() }
    }

    private var changed: Bool {
        guard let plan = model.plan else { return false }
        return preference != plan.dayPreference || structure != plan.structure
    }

    private func cards(_ plan: TrainerPlan) -> some View {
        let peak = model.editVolumes().map { Double($0.peak) * TrainerConstants.metersPerKilometer } ?? plan.peakMeters ?? 0
        return TrainerDaysCards(
            preference: Binding(get: { preference }, set: { next in
                preference = next
                structure = TrainerEngine.suggestedStructure(next)
            }),
            structure: $structure, strength: $strength,
            suggested: TrainerEngine.suggestedStructure(preference),
            meters: TrainerEngine.peakWeekMeters(structure: structure, peakMeters: peak, paces: plan.paces, target: plan.target),
            peakMeters: peak,
            warnings: TrainerEngine.dayWarnings(structure: structure, strength: model.strengthSessions, peakMeters: peak, paces: plan.paces, target: plan.target),
            showsStrength: false
        )
    }

    private func prefill() {
        guard !loaded, let plan = model.plan else { return }
        preference = plan.dayPreference
        structure = plan.structure
        strength = plan.strength
        loaded = true
    }

    private func save() {
        let preference = preference
        let structure = structure
        Task {
            await model.saveDays(preference: preference, structure: structure)
            dismiss()
        }
    }
}
