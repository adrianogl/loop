import SwiftUI

struct ScorePlaceholderGauge: View {
    let size: Double

    private typealias C = TodayConstants
    private typealias G = DSScoreGaugeConstants

    var body: some View {
        ZStack {
            Circle()
                .trim(from: 0, to: G.sweep)
                .rotation(.degrees(G.startDegrees))
                .stroke(BrandColors.neutralBar.opacity(G.trackOpacity), style: StrokeStyle(lineWidth: G.lineWidth, lineCap: .round, dash: C.placeholderDash))
            Text(C.placeholderScore)
                .font(BrandFonts.number(size * G.scoreRatio))
                .foregroundStyle(BrandColors.dim)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}
