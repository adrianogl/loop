import Insights
import SwiftUI

struct DSIntensityTick: View {
    let intensity: TrainerIntensity?

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: DSIntensityTickConstants.radius, style: .continuous)
        Group {
            if let intensity {
                shape.fill(TrainerDifficultyStyle.fill(intensity))
            } else {
                Color.clear
            }
        }
        .frame(width: DSIntensityTickConstants.width, height: DSIntensityTickConstants.height)
        .accessibilityHidden(true)
    }
}
