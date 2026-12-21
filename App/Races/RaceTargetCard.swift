import SwiftUI
import WorkoutAnalysis

struct RaceTargetCard: View {
    let target: RaceTargetData
    var weather: RaceWeatherReading?

    private typealias C = RacesConstants

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s2) {
            HStack(alignment: .firstTextBaseline) {
                Text(target.name).font(.headline).foregroundStyle(BrandColors.text).lineLimit(2)
                Spacer(minLength: DSSpacing.s2)
                CardLinkChevron()
            }
            Text([target.dateText, target.distanceText, RacesText.countdownText(days: target.days)].joined(separator: C.captionSeparator))
                .font(.caption).foregroundStyle(BrandColors.dim)
            HStack(alignment: .lastTextBaseline, spacing: DSSpacing.s2) {
                Text(target.predictionSeconds.map(WorkoutFormat.clock) ?? C.noValue)
                    .font(BrandFonts.number(C.targetNumberSize)).foregroundStyle(BrandColors.text)
                if let goal = target.goalSeconds {
                    Text(C.arrow + WorkoutFormat.clock(goal))
                        .font(BrandFonts.number(C.targetGoalSize)).foregroundStyle(BrandColors.dim)
                }
            }
            .lineLimit(1)
            .minimumScaleFactor(C.numberScale)
            if let gap = target.gapText {
                Text(target.gapBehind ? C.attentionMark + gap : gap)
                    .font(.subheadline)
                    .foregroundStyle(target.gapBehind ? BrandColors.attentionText : BrandColors.text)
            }
            if let weather {
                Text(RaceWeatherText.context(weather))
                    .font(.caption).foregroundStyle(BrandColors.dim)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .brandCard()
        .contentShape(Rectangle())
    }
}
