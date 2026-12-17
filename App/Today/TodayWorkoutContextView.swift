import SwiftUI

struct TodayWorkoutContextView: View {
    let context: TodayWorkoutContext

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(TodayConstants.workoutContextReadiness).font(.caption2).foregroundStyle(BrandColors.dim)
            Text(context.readiness).font(.subheadline.weight(.semibold)).foregroundStyle(BrandColors.text).monospacedDigit()
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(BrandColors.track, in: .dsInner)
    }
}
