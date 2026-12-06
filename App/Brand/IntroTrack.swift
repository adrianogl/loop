import SwiftUI

enum IntroTrack {
    private typealias G = TrackGlyphConstants

    static func drawRest(in context: inout GraphicsContext, geometry: IntroGeometry) {
        draw(in: &context, outer: geometry.outer, inner: geometry.inner, unit: geometry.unit, lap: 0, runner: 1)
    }

    static func draw(in context: inout GraphicsContext, outer: CGRect, inner: CGRect, unit: CGFloat, lap: Double, runner: Double) {
        context.stroke(inner.path, with: .color(BrandColors.accentFill.opacity(G.innerOpacity)), lineWidth: G.innerLineWidth * unit)
        context.stroke(outer.path, with: .color(BrandColors.accentFill), lineWidth: G.outerLineWidth * unit)
        guard runner > 0 else { return }
        let dot = TrackRunner(cornerRadius: outer.height / 2, fraction: G.runnerRestFraction + lap, diameter: G.runner.width * unit)
        context.fill(dot.path(in: outer), with: .color(BrandColors.text.opacity(runner)))
    }
}
