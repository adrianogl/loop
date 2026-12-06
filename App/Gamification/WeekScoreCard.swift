import Insights
import SwiftUI

struct WeekScoreCard: View {
    let display: WeekScoreDisplay

    private typealias C = GamificationConstants
    private typealias T = GamificationText

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s3) {
            HStack(spacing: DSSpacing.s3) {
                ring
                VStack(alignment: .leading, spacing: 2) {
                    DSCardLabel(T.weekScoreLabel)
                    Text(display.headline).font(.subheadline.weight(.bold)).foregroundStyle(BrandColors.text)
                }
                Spacer(minLength: 0)
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: C.partsSpacing), count: C.partsColumns), spacing: C.partsSpacing) {
                part(display.score.execution.map(String.init) ?? T.missing, T.execution)
                part(T.percent(display.score.volumePercent), T.volume)
                part(T.strengthCount(display.score), T.strength)
                part(T.sleepAverage(display.score.sleepSeconds), T.sleep)
            }
            if display.bars.count > 1 {
                bars
                Text(T.barsCaption).font(.caption).foregroundStyle(BrandColors.dim)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .brandCard()
    }

    private var ringColor: Color {
        display.isAboveExpected ? BrandColors.fitness : BrandColors.accentFill
    }

    private var ring: some View {
        ZStack {
            Circle().stroke(BrandColors.track, lineWidth: C.ringLine)
            Circle()
                .trim(from: 0, to: Double(display.score.value) / C.fullScore)
                .stroke(ringColor, style: StrokeStyle(lineWidth: C.ringLine, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Text("\(display.score.value)")
                .font(BrandFonts.number(C.ringTextSize))
                .foregroundStyle(BrandColors.text)
        }
        .padding(C.ringLine / 2)
        .frame(width: C.ringSize, height: C.ringSize)
        .accessibilityLabel("\(T.weekScoreLabel) \(display.score.value)")
    }

    private func part(_ value: String, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(value).font(BrandFonts.number(C.partValueSize)).foregroundStyle(BrandColors.text)
            Text(label).font(.caption).foregroundStyle(BrandColors.dim)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, DSSpacing.s3)
        .padding(.vertical, DSSpacing.s2)
        .background(BrandColors.track, in: .dsInner)
        .accessibilityElement(children: .combine)
    }

    private var bars: some View {
        GeometryReader { proxy in
            HStack(alignment: .bottom, spacing: C.barSpacing) {
                ForEach(display.bars) { bar in
                    RoundedRectangle(cornerRadius: C.barRadius, style: .continuous)
                        .fill(color(bar))
                        .frame(height: proxy.size.height * max(C.barMinimumShare, Double(bar.value) / C.fullScore))
                }
            }
            .frame(maxHeight: .infinity, alignment: .bottom)
        }
        .frame(height: C.barsHeight)
        .accessibilityHidden(true)
    }

    private func color(_ bar: PlanScoreBar) -> Color {
        if bar.isAboveExpected { return BrandColors.fitness }
        return bar.isShown ? BrandColors.accentFill : BrandColors.neutralBar
    }
}
