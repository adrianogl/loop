import SwiftUI

struct BrandIcon: View {
    var size: CGFloat
    var lap: Double?

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: size * BrandConstants.iconCornerRatio, style: .continuous)
        shape
            .fill(BrandColors.iconBase)
            .overlay {
                if let lap {
                    TrackGlyph(size: size, trackOpacity: TrackGlyphConstants.loaderTrackOpacity, showsRunner: false)
                    TrackLap(side: size, start: TrackGlyphConstants.runnerRestFraction, length: lap)
                } else {
                    TrackGlyph(size: size)
                }
            }
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}
