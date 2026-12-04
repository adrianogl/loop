import SwiftUI

enum IntroTrack {
    private typealias G = TrackGlyphConstants

    static func draw(in context: inout GraphicsContext, geometry: IntroGeometry, state: IntroTrackState) {
        let outerWidth = G.outerLineWidth * geometry.unit
        let corner = geometry.outer.height / 2
        let settling = 1 - state.morph
        if settling > 0 {
            context.stroke(
                lane(geometry.inner),
                with: .color(BrandColors.accentFill.opacity(G.innerOpacity * settling)),
                lineWidth: G.innerLineWidth * geometry.unit
            )
        }
        if state.morph == 0 {
            let base = 1 - (1 - IntroConstants.dimmedTrackOpacity) * state.dim
            context.stroke(lane(geometry.outer), with: .color(BrandColors.accentFill.opacity(base)), lineWidth: outerWidth)
            if state.lap > 0 {
                let trace = BrandLoaderRing(cornerRadius: corner, start: G.runnerRestFraction, length: state.lap).path(in: geometry.outer)
                context.stroke(trace, with: .color(BrandColors.accentFill), style: StrokeStyle(lineWidth: outerWidth, lineCap: .round))
            }
        }
        if settling > 0 {
            let runner = TrackRunner(cornerRadius: corner, fraction: G.runnerRestFraction + state.lap, diameter: G.runner.width * geometry.unit)
            context.fill(runner.path(in: geometry.outer), with: .color(BrandColors.text.opacity(settling)))
        }
        guard state.morph > 0, state.drain < 1 else { return }
        let rect = IntroGeometry.interpolate(geometry.outer, geometry.gaugeRect, state.morph)
        let width = outerWidth + (IntroConstants.gaugeLineWidth - outerWidth) * CGFloat(state.morph)
        context.stroke(
            ring(in: rect, drain: state.drain, score: state.score),
            with: .color(BrandColors.accentFill.opacity(1 - state.drain)),
            style: StrokeStyle(lineWidth: width, lineCap: .round)
        )
    }

    private static func lane(_ rect: CGRect) -> Path {
        Path(roundedRect: rect, cornerRadius: rect.height / 2)
    }

    private static func ring(in rect: CGRect, drain: Double, score: Int?) -> Path {
        guard drain > 0, let score else {
            return Path(roundedRect: rect, cornerRadius: min(rect.width, rect.height) / 2)
        }
        let fraction = min(max(Double(score) / 100, 0), 1)
        let start = Angle.degrees(TodayConstants.gaugeStartDegrees)
        var circle = Path()
        circle.addArc(
            center: CGPoint(x: rect.midX, y: rect.midY), radius: rect.width / 2,
            startAngle: start, endAngle: start + .degrees(360), clockwise: false
        )
        return circle.trimmedPath(from: 0, to: 1 - drain * (1 - TodayConstants.gaugeSweep * fraction))
    }
}
