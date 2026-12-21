import Insights
import SwiftUI
import WorkoutAnalysis

struct TrainerPaceEditCard: View {
    let history: TrainerPaces
    let racePace: Double?
    let isGoal: Bool
    @Binding var overrides: [TrainerPaceKind: Double]

    var body: some View {
        DSLaneGroup {
            ForEach(TrainerConstants.paceKinds, id: \.self) { kind in
                if let base = historyValue(kind) {
                    row(kind, base: base)
                }
            }
        }
    }

    private func historyValue(_ kind: TrainerPaceKind) -> Double? {
        switch kind {
        case .easy: history.easy
        case .long: history.long
        case .threshold: history.threshold
        case .vo2max: history.vo2max
        case .race: racePace
        }
    }

    @ViewBuilder
    private func row(_ kind: TrainerPaceKind, base: Double) -> some View {
        let name = TrainerText.paceKindName(kind, goal: isGoal)
        if let manual = overrides[kind] {
            VStack(alignment: .leading, spacing: 0) {
                DSStepperLane(
                    title: name, detail: TrainerText.paceManual, value: WorkoutFormat.clock(manual),
                    canDecrement: manual - TrainerEngine.editPaceStepSeconds >= TrainerEngine.editPaceRange.lowerBound,
                    canIncrement: manual + TrainerEngine.editPaceStepSeconds <= TrainerEngine.editPaceRange.upperBound,
                    onDecrement: { overrides[kind] = manual - TrainerEngine.editPaceStepSeconds },
                    onIncrement: { overrides[kind] = manual + TrainerEngine.editPaceStepSeconds }
                )
                Button(TrainerText.paceBackToHistory) { overrides[kind] = nil }
                    .buttonStyle(.ds(.text))
            }
        } else {
            Button { overrides[kind] = base.rounded() } label: {
                DSLane(title: name, detail: TrainerText.paceFromHistory, value: WorkoutFormat.clock(base))
            }
            .buttonStyle(.cardLink)
            .accessibilityHint(TrainerText.paceAdjust)
        }
    }
}

struct TrainerEditPreviewCard: View {
    let lines: [String]

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s2) {
            DSLaneGroup(title: TrainerText.previewTitle) {
                ForEach(lines, id: \.self) { line in
                    DSLane(title: line)
                }
            }
            if lines.isEmpty {
                Text(TrainerText.previewEmpty).font(.footnote).foregroundStyle(BrandColors.dim)
            }
        }
    }
}
