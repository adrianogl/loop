import SwiftUI

struct WordmarkTrack: View {
    var height: CGFloat

    var body: some View {
        let lanes = WordmarkTrackLanes(origin: .zero, height: height)
        Canvas { context, _ in
            context.stroke(lanes.inner.path, with: .color(BrandColors.accent.opacity(TrackGlyphConstants.innerOpacity)), lineWidth: lanes.innerLineWidth)
            context.stroke(lanes.outer.path, with: .color(BrandColors.accent), lineWidth: lanes.outerLineWidth)
        }
        .frame(width: lanes.glyphWidth, height: height)
        .accessibilityHidden(true)
    }
}

struct WordmarkTrackLanes: Equatable {
    var origin: CGPoint
    var height: CGFloat

    private typealias C = LoopWordmarkConstants
    private typealias G = TrackGlyphConstants

    var unit: CGFloat { height / C.glyphSize.height }
    var glyphWidth: CGFloat { C.glyphSize.width * unit }
    var outer: CGRect { place(C.outer) }
    var inner: CGRect { place(C.inner) }
    var outerLineWidth: CGFloat { C.outerLineWidth * unit }
    var innerLineWidth: CGFloat { C.innerLineWidth * unit }
    var runnerDiameter: CGFloat { G.runner.width * unit }

    private func place(_ rect: CGRect) -> CGRect {
        rect.offsetBy(dx: -C.glyphOrigin.x, dy: -C.glyphOrigin.y).scaled(by: unit).offsetBy(dx: origin.x, dy: origin.y)
    }
}

extension CGRect {
    var path: Path { Path(roundedRect: self, cornerRadius: height / 2) }
}
