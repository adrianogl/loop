import LoopCore
import Metrics
import SwiftUI

struct RaceBlockCard: View {
    let weeks: [BlockWeek]
    let blockStart: Day
    let today: Day
    let reading: String
    var longest: [Day: Double] = [:]

    private typealias C = RaceBlockConstants

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s2) {
            RaceSectionHeader(title: C.title, detail: C.unit)
            VStack(spacing: DSSpacing.s1) {
                bars
                RaceAxisLayout {
                    ForEach(labels, id: \.text) { label in
                        Text(label.text)
                            .font(.footnote)
                            .foregroundStyle(BrandColors.dim)
                            .lineLimit(1)
                            .layoutValue(key: RaceAxisPosition.self, value: label.position)
                    }
                }
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(RacesText.weeksSpoken(weeks, today: today))
            if !longest.isEmpty {
                Text(C.longLegend).font(.caption).foregroundStyle(BrandColors.dim)
            }
            Text(reading)
                .font(.subheadline)
                .foregroundStyle(BrandColors.text)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.vertical, DSSpacing.s2)
        }
    }

    private var bars: some View {
        let top = max(weeks.map(\.km).max() ?? 0, 1)
        return HStack(alignment: .bottom, spacing: weeks.count > C.denseCount ? C.denseSpacing : C.spacing) {
            ForEach(weeks, id: \.start) { week in
                bar(week)
                    .frame(maxWidth: .infinity)
                    .frame(height: max(C.height * week.km / top, C.minimumHeight))
                    .overlay(alignment: .bottom) {
                        if let km = longest[week.start] {
                            Rectangle().fill(BrandColors.text)
                                .frame(height: C.longHeight)
                                .offset(y: -C.height * km / top)
                        }
                    }
            }
        }
        .frame(height: C.height, alignment: .bottom)
    }

    @ViewBuilder
    private func bar(_ week: BlockWeek) -> some View {
        let shape = RoundedRectangle(cornerRadius: C.radius, style: .continuous)
        if week.start == weeks.last?.start {
            shape.fill(BrandColors.accentFill)
        } else if week.start == today.weekStart {
            shape.fill(BrandColors.text)
        } else if week.projected {
            shape
                .strokeBorder(BrandColors.dim, style: StrokeStyle(lineWidth: 1, dash: C.dash))
                .opacity(week.start < blockStart ? C.beforeBlockOpacity : C.projectedOpacity)
        } else {
            shape.fill(BrandColors.neutralBar)
        }
    }

    private var labels: [RaceAxisLabel] {
        RaceAxisBuilder.weeks(weeks, blockStart: blockStart, today: today)
    }
}
