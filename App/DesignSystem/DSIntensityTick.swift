import Insights
import SwiftUI

struct DSIntensityTick: View {
    let intensity: TrainerIntensity?

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: DSIntensityTickConstants.radius, style: .continuous)
        Group {
            if let intensity {
                TrainerIntensityFill(intensity: intensity, shape: shape)
            } else {
                Color.clear
            }
        }
        .frame(width: DSIntensityTickConstants.width, height: DSIntensityTickConstants.height)
        .accessibilityHidden(true)
    }
}

struct DSIntensityLegend: View {
    var body: some View {
        HStack(spacing: DSIntensityTickConstants.legendSpacing) {
            ForEach(DSIntensityTickConstants.legend, id: \.0) { intensity, name in
                HStack(spacing: DSIntensityTickConstants.swatchSpacing) {
                    DSIntensityTick(intensity: intensity)
                    Text(name).font(.caption2).foregroundStyle(BrandColors.dim)
                }
            }
        }
        .accessibilityElement(children: .combine)
    }
}
