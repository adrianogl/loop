import SwiftUI
import LoopCore
import WorkoutAnalysis

struct RaceWeatherLine: View {
    private typealias B = RunWeatherBandConstants
    let reading: RaceWeatherReading

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Image(systemName: B.symbol).font(.subheadline.weight(.semibold))
                Text(RunWeatherText.degrees(reading.weather))
                    .font(BrandFonts.number(B.degreeFontSize))
                Text(B.captionLabel).font(.subheadline.weight(.semibold))
            }
            .foregroundStyle(BrandColors.dim)
            Text(RaceWeatherText.context(reading))
                .font(.footnote)
                .foregroundStyle(BrandColors.text.opacity(0.85))
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(B.padding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(BrandColors.dim.opacity(B.backgroundOpacity), in: RoundedRectangle(cornerRadius: B.cornerRadius, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

enum RaceWeatherText {
    private typealias C = RaceWeatherConstants

    static func context(_ reading: RaceWeatherReading) -> String {
        [
            reading.weather.dewPoint.map { String(format: C.dewPointFormat, Int($0.rounded())) },
            String(format: C.hoursFormat, reading.startHour, reading.endHour),
            reading.source == .forecast ? C.forecastLabel : C.typicalLabel,
        ].compactMap { $0 }.joined(separator: C.separator)
    }
}
