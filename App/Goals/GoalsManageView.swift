import SwiftUI

struct GoalsManageView: View {
    @AppStorage(AppConstants.weeklyGoalDefaultsKey) private var weeklyGoal = 0

    private typealias C = GoalsConstants

    var body: some View {
        Form {
            Section {
                DSStepperLane(
                    title: C.weeklyTitle,
                    value: weeklyGoal > 0 ? String(format: C.weeklyKmFormat, weeklyGoal) : C.weeklyNone,
                    canDecrement: weeklyGoal > AppConstants.weeklyGoalRange.lowerBound,
                    canIncrement: weeklyGoal < AppConstants.weeklyGoalRange.upperBound,
                    onDecrement: { weeklyGoal = max(weeklyGoal - AppConstants.weeklyGoalStep, AppConstants.weeklyGoalRange.lowerBound) },
                    onIncrement: { weeklyGoal = min(weeklyGoal + AppConstants.weeklyGoalStep, AppConstants.weeklyGoalRange.upperBound) }
                )
            } header: {
                DSSectionTitle(C.weeklyTitle)
            } footer: {
                Text(C.weeklyFooter)
            }
            GoalsSection()
        }
        .scrollContentBackground(.hidden)
        .background(BrandBackground())
        .navigationTitle(C.sectionTitle)
        .navigationBarTitleDisplayMode(.inline)
    }
}
