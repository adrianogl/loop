import SwiftUI

struct GoalsManageView: View {
    @AppStorage(AppConstants.weeklyGoalDefaultsKey) private var weeklyGoal = 0

    private typealias C = GoalsConstants

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DSSpacing.s2) {
                DSLaneGroup(first: true) {
                    DSStepperLane(
                        title: C.weeklyTitle,
                        value: weeklyGoal > 0 ? String(format: C.weeklyKmFormat, weeklyGoal) : C.weeklyNone,
                        canDecrement: weeklyGoal > AppConstants.weeklyGoalRange.lowerBound,
                        canIncrement: weeklyGoal < AppConstants.weeklyGoalRange.upperBound,
                        onDecrement: { weeklyGoal = max(weeklyGoal - AppConstants.weeklyGoalStep, AppConstants.weeklyGoalRange.lowerBound) },
                        onIncrement: { weeklyGoal = min(weeklyGoal + AppConstants.weeklyGoalStep, AppConstants.weeklyGoalRange.upperBound) }
                    )
                }
                Text(C.weeklyFooter).font(.footnote).foregroundStyle(BrandColors.dim)
                GoalsSection()
            }
            .padding(.horizontal, BrandConstants.screenPadding)
            .padding(.bottom, DSSpacing.s6)
        }
        .background(BrandBackground())
        .navigationTitle(C.sectionTitle)
        .navigationBarTitleDisplayMode(.inline)
    }
}
