import SwiftUI

enum IntroTrack {
    private typealias G = TrackGlyphConstants

    static func drawRest(in context: inout GraphicsContext, geometry: IntroGeometry) {
        draw(in: &context, lanes: IntroTrackLanes(geometry: geometry), lap: 0, runner: 1)
    }

    static func draw(in context: inout GraphicsContext, lanes: IntroTrackLanes, lap: Double, runner: Double) {
        context.stroke(lanes.inner.path, with: .color(BrandColors.accent.opacity(G.innerOpacity)), lineWidth: lanes.innerLineWidth)
        context.stroke(lanes.outer.path, with: .color(BrandColors.accent), lineWidth: lanes.outerLineWidth)
        guard runner > 0 else { return }
        let dot = TrackRunner(cornerRadius: lanes.outer.height / 2, fraction: G.runnerRestFraction + lap, diameter: lanes.runnerDiameter)
        context.fill(dot.path(in: lanes.outer), with: .color(BrandColors.text.opacity(runner)))
    }
}
