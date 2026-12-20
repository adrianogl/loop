import SwiftUI

struct ReadinessRuler: View {
    let score: Int?
    var showsLabels = false

    private typealias C = TodayConstants

    var body: some View {
        VStack(spacing: DSSpacing.s1) {
            GeometryReader { proxy in
                let width = proxy.size.width
                let moderate = width * Double(C.moderateThreshold) / 100
                let hard = width * Double(C.hardThreshold) / 100
                ZStack(alignment: .leading) {
                    HStack(spacing: C.rulerGap) {
                        Capsule().fill(Self.band(for: 0)).frame(width: max(moderate - C.rulerGap, 0))
                        Capsule().fill(Self.band(for: C.moderateThreshold)).frame(width: max(hard - moderate - C.rulerGap, 0))
                        Capsule().dsStriped(Self.band(for: C.hardThreshold), stripe: BrandColors.intensityStripe)
                    }
                    .frame(height: C.rulerHeight)
                    if let score {
                        Capsule()
                            .fill(BrandColors.text)
                            .overlay(Capsule().stroke(BrandColors.background, lineWidth: 1))
                            .frame(width: C.rulerMarkerWidth, height: C.rulerMarkerHeight)
                            .offset(x: min(max(width * Double(score) / 100 - C.rulerMarkerWidth / 2, 0), width - C.rulerMarkerWidth))
                    }
                }
                .frame(maxHeight: .infinity)
            }
            .frame(height: C.rulerMarkerHeight)
            if showsLabels {
                HStack {
                    Text(C.rulerRestRange)
                    Spacer()
                    Text(C.rulerModerateRange)
                    Spacer()
                    Text(C.rulerHardRange)
                }
                .font(.caption2)
                .foregroundStyle(BrandColors.dim)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(score.map { "\(C.readinessTitle) \($0): \(C.rulerRestRange), \(C.rulerModerateRange), \(C.rulerHardRange)" } ?? C.readinessTitle)
    }

    static func band(for score: Int) -> Color {
        if score < TodayConstants.moderateThreshold { return BrandColors.intensityLight }
        if score < TodayConstants.hardThreshold { return BrandColors.intensityModerate }
        return BrandColors.intensityHard
    }
}
