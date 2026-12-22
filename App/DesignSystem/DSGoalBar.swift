import Metrics
import SwiftUI

struct DSGoalBar: View {
    let today: Double
    let target: Double
    var height: CGFloat = DSGoalBarConstants.height

    var body: some View {
        DSProgressBar(value: goalProximity(today: today, target: target), color: BrandColors.accentFill, height: height)
    }
}
