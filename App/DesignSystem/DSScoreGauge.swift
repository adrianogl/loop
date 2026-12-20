import SwiftUI

struct DSScoreGauge: View {
    let score: Int
    let size: Double
    var moderate = TodayConstants.moderateThreshold
    var hard = TodayConstants.hardThreshold
    var accessibilityName = TodayConstants.readinessTitle
    var provisional = false

    private typealias G = DSScoreGaugeConstants

    var body: some View {
        ZStack {
            ForEach(Array(segments.enumerated()), id: \.offset) { _, segment in
                arc(from: segment.from + G.gap, to: segment.to - G.gap)
                    .stroke((provisional ? BrandColors.neutralBar : segment.color).opacity(G.trackOpacity), style: StrokeStyle(lineWidth: G.lineWidth, lineCap: .round))
            }
            arc(from: 0, to: fraction)
                .stroke(fill, style: StrokeStyle(lineWidth: G.lineWidth, lineCap: .round))
            Circle()
                .fill(BrandColors.text)
                .overlay(Circle().strokeBorder(BrandColors.background, lineWidth: 3))
                .frame(width: G.markerSize, height: G.markerSize)
                .offset(markerOffset)
            VStack(spacing: 0) {
                Text("\(score)")
                    .font(BrandFonts.number(size * G.scoreRatio))
                    .foregroundStyle(textColor)
                Text(provisional ? G.previewBadge : G.scale)
                    .font(provisional ? .caption2.weight(.semibold) : .caption2)
                    .foregroundStyle(BrandColors.dim)
            }
        }
        .frame(width: size, height: size)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(provisional ? "\(accessibilityName) \(score) de 100, \(G.previewBadge)" : "\(accessibilityName) \(score) de 100")
    }

    private var fill: Color {
        if provisional { return BrandColors.neutralBar }
        if score < moderate { return BrandColors.rest }
        if score < hard { return BrandColors.attention }
        return BrandColors.readyFill
    }

    private var textColor: Color {
        if provisional { return BrandColors.neutralText }
        if score < moderate { return BrandColors.rest }
        if score < hard { return BrandColors.attentionText }
        return BrandColors.ready
    }

    private var fraction: Double { min(max(Double(score) / 100, 0), 1) }

    private var segments: [(from: Double, to: Double, color: Color)] {
        let low = Double(moderate) / 100
        let high = Double(hard) / 100
        return [(0, low, BrandColors.rest), (low, high, BrandColors.attention), (high, 1, BrandColors.readyFill)]
    }

    private func arc(from start: Double, to end: Double) -> some Shape {
        Circle()
            .trim(from: start * G.sweep, to: end * G.sweep)
            .rotation(.degrees(G.startDegrees))
    }

    private var markerOffset: CGSize {
        let radians = (G.startDegrees + fraction * G.sweep * 360) * .pi / 180
        let radius = size / 2
        return CGSize(width: radius * cos(radians), height: radius * sin(radians))
    }
}
