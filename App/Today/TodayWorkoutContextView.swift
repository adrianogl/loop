import SwiftUI

struct TodayWorkoutContextView: View {
    let context: TodayWorkoutContext

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s2) {
            HStack(alignment: .top, spacing: DSSpacing.s2) {
                if let readiness = context.readiness {
                    item(TodayConstants.workoutContextReadiness, value: readiness)
                }
                if let title = context.weatherTitle, let weather = context.weather {
                    item(title, value: weather)
                }
            }
            Text(TodayConstants.workoutContextNote).font(.caption).foregroundStyle(BrandColors.dim)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(BrandColors.track, in: .dsInner)
    }

    private func item(_ title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(title).font(.caption2).foregroundStyle(BrandColors.dim)
            Text(value).font(.subheadline.weight(.semibold)).foregroundStyle(BrandColors.text).monospacedDigit()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
