import SwiftUI
import WorkoutAnalysis

struct TrainingEffectCard: View {
    let effect: TrainingEffectData
    var showsLabel = true

    private typealias C = WorkoutDetailConstants

    var body: some View {
        DSLaneGroup(title: showsLabel ? C.effectTitle : nil) {
            DSLane(title: C.effectSummaryTitle, value: effect.label.flatMap { C.effectLabels[$0] } ?? C.effectFallback, style: .strong)
            if effect.aerobic == nil && effect.anaerobic == nil {
                DSLane(title: C.effectEmpty, dimmed: true)
            }
            if let aerobic = effect.aerobic {
                DSLane(title: C.effectAerobicShort, detail: level(aerobic), value: TodayText.decimal(aerobic, fractionDigits: 1))
            }
            if let anaerobic = effect.anaerobic {
                DSLane(title: C.effectAnaerobicShort, detail: level(anaerobic), value: TodayText.decimal(anaerobic, fractionDigits: 1))
            }
            if let seconds = effect.highZoneSeconds {
                DSLane(title: C.effectHighZones, value: WorkoutFormat.clock(seconds))
            }
        }
    }

    private func level(_ value: Double) -> String {
        let index = min(max(Int(value), 0), C.effectLevels.count - 1)
        return C.effectLevels[index]
    }
}
