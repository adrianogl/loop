import SwiftUI
import LoopCore

struct SummaryHeader: View {
    let summary: WorkoutSummary
    var weather: RunWeather?
    var score: Int?
    var scorePending: ScorePending?
    var withoutWind = false
    var headline: String?
    var perfectLine: String?
    var activityId: Int64?
    var isFreeRun = false
    var freeRunHeadline: FreeRunHeadline?
    var showsOval = true

    private typealias C = SummaryHeaderConstants

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s4) {
            Text(isFreeRun ? summary.dateText + FreeRunConstants.dateSuffix : summary.dateText)
                .font(.footnote)
                .foregroundStyle(BrandColors.dim)
            HStack(alignment: .center, spacing: DSSpacing.s4) {
                if showsOval, score != nil || scorePending != nil {
                    VStack(spacing: DSSpacing.s1) {
                        oval
                        if score != nil, scorePending == nil {
                            Text(C.scoreCaption).font(.caption2).foregroundStyle(BrandColors.dim)
                        }
                    }
                }
                VStack(alignment: .leading, spacing: DSSpacing.s1) {
                    if isPerfect {
                        DSChip(text: C.perfectChip, tone: .accent, style: .solid)
                    }
                    Text(summary.title)
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(BrandColors.text)
                        .fixedSize(horizontal: false, vertical: true)
                    if scorePending == nil, withoutWind, score != nil {
                        Text(ScoreLoadingConstants.withoutWind)
                            .font(.footnote).foregroundStyle(BrandColors.dim).fixedSize(horizontal: false, vertical: true)
                    }
                    if let pending = scorePending {
                        Text(ScoreLoadingConstants.title).font(.subheadline.weight(.semibold)).foregroundStyle(BrandColors.attentionText)
                        Text(pending == .weather ? ScoreLoadingConstants.weatherReason : ScoreLoadingConstants.workoutReason)
                            .font(.subheadline).foregroundStyle(BrandColors.dim).fixedSize(horizontal: false, vertical: true)
                    } else if summary.hasPrescription || !summary.subtitle.isEmpty {
                        HStack(spacing: DSSpacing.s2) {
                            if summary.hasPrescription { PlannedBadge() }
                            Text(summary.subtitle).font(.subheadline).foregroundStyle(BrandColors.dim)
                        }
                    }
                }
            }
            if let freeRunHeadline {
                DSAnswerHeadline(primary: freeRunHeadline.primary, secondary: freeRunHeadline.secondary, level: .subpage)
            } else if isPerfect {
                DSAnswerHeadline(primary: ScoreConstants.perfectTitle + ".", secondary: perfectLine, level: .subpage)
            } else if let headline, !headline.isEmpty {
                DSAnswerHeadline(primary: headline, level: .subpage)
            }
            VStack(alignment: .leading, spacing: DSSpacing.s1) {
                grid
                if let weather, let line = RunWeatherText.summary(weather) {
                    Text(line).font(.footnote).foregroundStyle(BrandColors.dim).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var isPerfect: Bool { (score ?? 0) >= ScoreConstants.perfectScore }

    @ViewBuilder
    private var oval: some View {
        if scorePending != nil {
            DSTrackOval(state: .waiting, scale: .workout, accessibilityName: ScoreConstants.breakdownTitle)
        } else if let score {
            WorkoutScoreOval(score: score, activityId: activityId)
        }
    }

    private var grid: some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: C.gridSpacing), GridItem(.flexible(), spacing: C.gridSpacing)], spacing: 0) {
            ForEach(items, id: \.caption) { item in
                DSLane(title: item.caption, value: item.value, dimmed: true)
            }
        }
    }

    private var items: [DSStatItem] {
        var list: [(String?, String)] = [
            (summary.distanceText.map { $0 + C.kilometerSuffix }, C.distance), (summary.durationText, C.duration), (summary.paceText.map(stripUnit), C.pace),
            (summary.averageHeartRateText, C.heartRate), (summary.maxHeartRateText, C.maxHeartRate), (summary.elevationText, C.elevation),
            (summary.loadText, summary.loadCaption), (summary.bestKilometerText, C.bestKilometer),
        ]
        if let weather { list.append((RunWeatherText.degrees(weather), C.weather)) }
        return list.compactMap { value, caption in value.map { DSStatItem(value: $0, caption: caption) } }
    }

    private func stripUnit(_ pace: String) -> String {
        pace.replacingOccurrences(of: " \(WorkoutConstants.paceUnit)", with: "")
    }
}
