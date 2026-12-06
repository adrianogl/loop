import Insights
import SwiftUI
import TrainingCore

struct TrainerPlanDaysCard: View {
    let structure: [Int: TrainerDayKind]
    let onChange: () -> Void

    private typealias C = TrainerPlanScreenConstants
    private typealias T = TrainerPlanScreenText

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(T.daysLegend).font(.caption).foregroundStyle(BrandColors.dim)
                .padding(.bottom, C.rowsTop)
            HStack(spacing: C.daySpacing) {
                ForEach(WeekStart.current.isoWeekdays, id: \.self) { weekday in
                    circle(weekday, kind: structure[weekday] ?? .off)
                }
            }
            .padding(.bottom, C.rowsTop)
            Button(action: onChange) { TrainerPlanRow(title: T.changeDays, value: nil, showsChevron: true) }
                .buttonStyle(.plain)
        }
        .brandCard()
    }

    @ViewBuilder
    private func circle(_ weekday: Int, kind: TrainerDayKind) -> some View {
        let letter = Text(C.weekdayInitials[weekday - 1]).font(.footnote.weight(.bold))
            .frame(width: C.dayCircle, height: C.dayCircle)
        switch kind {
        case .long:
            letter.foregroundStyle(BrandColors.onAccent).background(BrandColors.accentFill, in: Circle())
        case .off:
            letter.foregroundStyle(BrandColors.dim)
                .overlay(Circle().stroke(BrandColors.dim, style: StrokeStyle(lineWidth: C.offLineWidth, dash: C.offDash)))
        default:
            letter.foregroundStyle(BrandColors.neutralText).background(BrandColors.iconTile, in: Circle())
        }
    }
}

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
            TrainerPlanPageFrame(title: T.changeDays) {
                Text(T.daysFooter).font(.footnote).foregroundStyle(BrandColors.dim)
                if loaded, let plan = model.plan { cards(plan) }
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
