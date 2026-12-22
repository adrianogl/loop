import Insights
import SwiftUI
import WorkoutAnalysis

struct GoalsListCard: View {
    let snapshots: [GoalSnapshot]
    let onOpen: (GoalSheet) -> Void
    @AppStorage(AppConstants.weeklyGoalDefaultsKey) private var weeklyGoal = 0

    private typealias C = GoalsConstants

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                DSSectionTitle(C.withoutRaceTitle)
                Button { onOpen(.all) } label: {
                    HStack(spacing: DSSpacing.s1) {
                        Text(RacesConstants.manageGoals).font(.subheadline)
                        CardLinkChevron()
                    }
                    .foregroundStyle(BrandColors.dim)
                    .fixedSize()
                    .frame(minHeight: DSLaneConstants.minHeight)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(RacesConstants.manageGoalsLabel)
            }
            .padding(.top, DSSpacing.s3)
            if snapshots.isEmpty && weeklyGoal == 0 {
                DSLane(title: C.emptyTitle, dimmed: true) {
                    Button(C.newGoal) { onOpen(.new) }
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(BrandColors.accent)
                        .frame(minHeight: DSButtonConstants.height)
                }
            }
            ForEach(snapshots, id: \.id) { snapshot in
                Button { onOpen(.edit(snapshot.id)) } label: { GoalLane(snapshot: snapshot) }
                    .buttonStyle(.cardLink)
            }
            if weeklyGoal > 0 {
                Button { onOpen(.all) } label: {
                    DSLane(title: C.weeklyTitle, value: String(format: C.weeklyKmFormat, weeklyGoal), showsChevron: true)
                }
                .buttonStyle(.cardLink)
            }
        }
        .padding(.bottom, DSSpacing.s6)
    }
}

struct GoalLane: View {
    let snapshot: GoalSnapshot

    var body: some View {
        if case .time(let progress) = snapshot.progress, let target = snapshot.targetSeconds {
            DSGoalBlock(
                title: GoalsText.title(snapshot), titleFont: .headline, gap: GoalsText.status(snapshot)?.text,
                today: progress.todaySeconds, target: target,
                leading: RacesText.todayText(progress.todaySeconds), trailing: GoalsText.subtitle(snapshot)
            )
            .padding(.vertical, DSSpacing.s4)
            .overlay(alignment: .top) { Rectangle().fill(BrandColors.line).frame(height: 1) }
            .contentShape(Rectangle())
        } else {
            DSLane(title: GoalsText.title(snapshot), detail: GoalsText.subtitle(snapshot), showsChevron: true) {
                if let status = GoalsText.status(snapshot) {
                    Text(status.good ? status.text : RacesConstants.attentionMark + status.text)
                        .font(.subheadline)
                        .foregroundStyle(status.good ? BrandColors.dim : BrandColors.attentionText)
                }
            }
        }
    }
}
