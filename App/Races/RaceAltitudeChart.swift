import Charts
import SwiftUI

struct RaceAltitudeChart: View {
    let points: [GPXPoint]

    var body: some View {
        let step = max(1, points.count / RacesConstants.altitudeChartSamples)
        let sampled = stride(from: 0, to: points.count, by: step).map { points[$0] }
        let low = (sampled.map(\.altitude).min() ?? 0) - RacesConstants.altitudeChartFloor
        Chart {
            ForEach(Array(sampled.enumerated()), id: \.offset) { _, point in
                AreaMark(x: .value("Distância", point.distance), yStart: .value("Base", low), yEnd: .value("Altitude", point.altitude))
                    .foregroundStyle(BrandColors.track)
                LineMark(x: .value("Distância", point.distance), y: .value("Altitude", point.altitude))
                    .foregroundStyle(BrandColors.dim)
            }
        }
        .chartYScale(domain: .automatic(includesZero: false))
        .chartXAxis(.hidden)
        .chartYAxis(.hidden)
        .frame(height: RacesConstants.altitudeChartHeight)
    }
}
