import SwiftUI
import WorkoutAnalysis

struct RaceTimelineRow<HeaderLink: View, GoalLink: View>: View {
    let isNext: Bool
    let isLast: Bool
    let isSelected: Bool
    @ViewBuilder var header: HeaderLink
    @ViewBuilder var goal: GoalLink

    private typealias C = RaceTimelineConstants

    var body: some View {
        VStack(alignment: .leading, spacing: C.goalSpacing) {
            header
            goal
        }
        .padding(isSelected ? C.selectionPadding : 0)
        .background(isSelected ? BrandColors.track : Color.clear, in: RoundedRectangle(cornerRadius: DSRadius.medium, style: .continuous))
        .padding(isSelected ? -C.selectionPadding : 0)
        .padding(.leading, C.railWidth)
        .padding(.bottom, C.rowSpacing)
        .background(alignment: .topLeading) { rail }
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var rail: some View {
        VStack(spacing: C.dotGap) {
            Circle()
                .fill(isNext ? BrandColors.accentFill : Color.clear)
                .overlay { if !isNext { Circle().strokeBorder(BrandColors.dim, lineWidth: C.dotStroke) } }
                .frame(width: C.dotSize, height: C.dotSize)
                .padding(.top, C.dotTop)
            Rectangle()
                .fill(BrandColors.line)
                .frame(width: C.lineWidth)
                .padding(.bottom, isLast ? C.rowSpacing : -C.dotTop + C.dotGap)
        }
        .frame(width: C.dotSize)
        .accessibilityHidden(true)
    }
}

struct RaceTimelineHeader: View {
    let target: RaceTargetData
    var weather: RaceWeatherReading?

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .firstTextBaseline, spacing: DSSpacing.s2) {
                Text(target.name)
                    .font(.headline)
                    .foregroundStyle(BrandColors.text)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: DSSpacing.s2)
                HStack(spacing: DSSpacing.s1) {
                    Text(target.dateText).font(.subheadline)
                    CardLinkChevron()
                }
                .foregroundStyle(BrandColors.dim)
                .fixedSize()
            }
            Text(RacesText.timelineCaption(target, weather: weather))
                .font(.subheadline)
                .foregroundStyle(BrandColors.dim)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, minHeight: RaceTimelineConstants.headerHeight, alignment: .topLeading)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}
