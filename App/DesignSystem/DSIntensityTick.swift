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
