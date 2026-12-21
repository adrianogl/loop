import Insights
import SwiftUI
import WorkoutAnalysis

struct TodayGoalBlock: View {
    let snapshot: GoalSnapshot
    let today: Double
    let target: Double

    private typealias C = TodayConstants

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s1) {
            HStack(alignment: .firstTextBaseline) {
                Text(GoalsText.title(kind: snapshot.kind, distanceKm: snapshot.distanceKm, targetSeconds: snapshot.targetSeconds))
                    .font(.subheadline)
                    .foregroundStyle(BrandColors.text)
                Spacer()
                if let status = TodayOutlookText.goalStatus(snapshot) {
                    Text(status.text).font(.subheadline).foregroundStyle(BrandColors.dim)
                }
            }
            HStack(alignment: .lastTextBaseline) {
                Text(WorkoutFormat.clock(today))
                    .font(BrandFonts.number(C.goalBigSize))
                    .foregroundStyle(BrandColors.text)
                Spacer()
                Text(String(format: C.goalTargetFormat, WorkoutFormat.clock(target)))
                    .font(BrandFonts.number(C.goalTargetSize))
                    .foregroundStyle(BrandColors.dim)
            }
            DSProgressBar(value: min(target / max(today, 1), 1), color: BrandColors.text, height: C.goalBarHeight)
        }
        .accessibilityElement(children: .combine)
    }

    static func timeGoal(_ snapshot: GoalSnapshot) -> (snapshot: GoalSnapshot, today: Double, target: Double)? {
        guard case .time(let progress) = snapshot.progress, progress.achievedOn == nil, let today = progress.todaySeconds, let target = snapshot.targetSeconds else { return nil }
        return (snapshot, today, target)
    }
}
