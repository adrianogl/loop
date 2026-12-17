import SwiftUI
import LoopCore

struct SummaryHeader: View {
    let summary: WorkoutSummary
    var weather: RunWeather?

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(summary.dateText)
                        .font(.subheadline)
                        .foregroundStyle(BrandColors.dim)
                    Text(summary.title)
                        .font(.title2.bold())
                        .foregroundStyle(BrandColors.text)
                }
                Spacer(minLength: 0)
            }
            if summary.hasPrescription || !summary.subtitle.isEmpty {
                HStack(spacing: 8) {
                    if summary.hasPrescription {
                        PlannedBadge()
                    }
                    Text(summary.subtitle)
                        .font(.subheadline)
                        .foregroundStyle(BrandColors.dim)
                }
            }
            DSStatGrid(items: items)
                .padding(.top, 12)
            if let weather {
                weatherCard(weather).padding(.top, 14)
            }
        }
        .padding(.bottom, weather == nil ? 0 : RunWeatherBandConstants.headerBottomSpacing)
    }

    private var items: [DSStatItem] {
        [
            (summary.distanceText, "km"), (summary.durationText, "tempo"), (summary.paceText.map(stripUnit), "pace médio"),
            (summary.averageHeartRateText, "FC média"), (summary.elevationText, "desnível"), (summary.loadText, summary.loadCaption),
            (summary.bestKilometerText, SummaryHeaderConstants.bestKilometer), (summary.maxHeartRateText, SummaryHeaderConstants.maxHeartRate),
        ].compactMap { value, caption in value.map { DSStatItem(value: $0, caption: caption) } }
    }

    private func weatherCard(_ weather: RunWeather) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Image(systemName: RunWeatherBandConstants.symbol).font(.subheadline.weight(.semibold))
                Text(RunWeatherText.degrees(weather)).font(BrandFonts.number(24))
                Text(RunWeatherBandConstants.captionLabel).font(.subheadline.weight(.semibold))
            }
            .foregroundStyle(BrandColors.text)
            if let summary = RunWeatherText.summary(weather) {
                Text(summary)
                    .font(.footnote)
                    .foregroundStyle(BrandColors.text.opacity(0.85))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(RunWeatherBandConstants.padding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(BrandColors.text.opacity(RunWeatherBandConstants.backgroundOpacity), in: RoundedRectangle(cornerRadius: RunWeatherBandConstants.cornerRadius, style: .continuous))
    }

    private func stripUnit(_ pace: String) -> String {
        pace.replacingOccurrences(of: " \(WorkoutConstants.paceUnit)", with: "")
    }
}
