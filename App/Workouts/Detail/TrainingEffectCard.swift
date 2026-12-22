import SwiftUI
import WorkoutAnalysis

struct TrainingEffectCard: View {
    let effect: TrainingEffectData

    private typealias C = WorkoutDetailConstants

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s2) {
            DSSectionTitle(C.effectTitle, trailing: effect.label.flatMap { C.effectLabels[$0] })
            if effect.aerobic == nil && effect.anaerobic == nil {
                Text(C.effectEmpty).font(.footnote).foregroundStyle(BrandColors.dim)
            }
            if !items.isEmpty { DSNumberRow(items: items) }
        }
    }

    private var items: [DSStatItem] {
        [
            effect.aerobic.map { DSStatItem(value: TodayText.decimal($0, fractionDigits: 1), caption: caption(C.effectAerobicShort, $0)) },
            effect.anaerobic.map { DSStatItem(value: TodayText.decimal($0, fractionDigits: 1), caption: caption(C.effectAnaerobicShort, $0)) },
            effect.highZoneSeconds.map { DSStatItem(value: WorkoutFormat.clock($0), caption: C.effectHighZones) },
        ].compactMap { $0 }
    }

    private func caption(_ name: String, _ value: Double) -> String {
        name + "\n" + C.effectLevels[min(max(Int(value), 0), C.effectLevels.count - 1)]
    }
}
