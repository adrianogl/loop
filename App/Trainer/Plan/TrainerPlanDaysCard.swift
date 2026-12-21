import Insights
import SwiftUI
import LoopCore

struct TrainerPlanDaysStrip: View {
    let structure: [Int: TrainerDayKind]
    let onChange: () -> Void

    private typealias C = TrainerPlanScreenConstants
    private typealias T = TrainerPlanScreenText

    var body: some View {
        VStack(alignment: .leading, spacing: C.rowsTop) {
            HStack(spacing: C.daySpacing) {
                ForEach(WeekStart.current.isoWeekdays, id: \.self) { weekday in
                    cell(weekday, kind: structure[weekday] ?? .off)
                }
            }
            .padding(.top, C.rowsTop)
            .accessibilityHidden(true)
            HStack(alignment: .firstTextBaseline) {
                Text(T.daysLegend).font(.caption).foregroundStyle(BrandColors.dim)
                Spacer(minLength: DSSpacing.s2)
                Button(T.changeDays, action: onChange)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(BrandColors.accent)
                    .buttonStyle(.plain)
                    .frame(minHeight: DSLaneConstants.minHeight)
            }
        }
    }

    @ViewBuilder
    private func cell(_ weekday: Int, kind: TrainerDayKind) -> some View {
        let shape = RoundedRectangle(cornerRadius: DSRadius.small, style: .continuous)
        let letter = Text(C.weekdayInitials[weekday - 1]).font(.footnote.weight(.bold))
            .frame(maxWidth: .infinity, minHeight: C.dayCircle)
        switch kind {
        case .long:
            letter.foregroundStyle(BrandColors.background).background(shape.dsStriped(BrandColors.intensityHard, stripe: BrandColors.intensityStripe))
        case .off:
            letter.foregroundStyle(BrandColors.dim)
                .overlay(shape.stroke(BrandColors.dim, style: StrokeStyle(lineWidth: C.offLineWidth, dash: C.offDash)))
        default:
            letter.foregroundStyle(BrandColors.background).background(BrandColors.intensityHard, in: shape)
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
