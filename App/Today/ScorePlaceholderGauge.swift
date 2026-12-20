import SwiftUI

struct ScorePlaceholderGauge: View {
    let size: Double

    private typealias C = TodayConstants

    var body: some View {
        ZStack {
            Circle()
                .trim(from: 0, to: C.gaugeSweep)
                .rotation(.degrees(C.gaugeStartDegrees))
                .stroke(BrandColors.neutralBar.opacity(C.gaugeTrackOpacity), style: StrokeStyle(lineWidth: C.gaugeLineWidth, lineCap: .round, dash: C.placeholderDash))
            Text(C.placeholderScore)
                .font(BrandFonts.number(size * C.gaugeScoreRatio))
                .foregroundStyle(BrandColors.dim)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}
