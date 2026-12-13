import Insights
import SwiftUI

struct TrainerRunStats: View {
    let run: TrainerRun

    var body: some View {
        ForEach(Array(Self.items(run).enumerated()), id: \.offset) { _, item in
            HStack {
                Text(item.0).font(.footnote).foregroundStyle(BrandColors.dim)
                Spacer()
                Text(item.1).font(.footnote.weight(.semibold)).foregroundStyle(BrandColors.text).monospacedDigit()
            }
        }
    }

    static func items(_ run: TrainerRun) -> [(String, String)] {
        var items = [(TrainerText.runDistance, TrainerText.distance(run.meters))]
        let blocks = run.blocksPaceSeconds != nil
        if let pace = TrainerText.runPace(run) { items.append((blocks ? TrainerText.runBlocksPace : TrainerText.runPace, pace)) }
        if let heartRate = blocks ? run.blocksHeartRate : run.averageHeartRate {
            items.append((blocks ? TrainerText.runBlocksHeartRate : TrainerText.runHeartRate, "\(Int(heartRate.rounded())) bpm"))
        }
        if let onTarget = run.activeOnTarget, let total = run.activeTotal { items.append((TrainerText.runOnTarget, "\(onTarget) de \(total)")) }
        if let pauses = run.pauses { items.append((TrainerText.runPauses, "\(pauses)")) }
        if let crossings = run.crossingStops, crossings > 0 { items.append((TrainerText.runCrossingStops, "\(crossings)")) }
        if let fade = run.fadeKm { items.append((TrainerText.runFade, "\(fade)")) }
        return items
    }
}
