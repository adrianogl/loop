import Insights
import SwiftUI

struct GoalsListCard: View {
    let snapshots: [GoalSnapshot]
    let onOpen: (GoalSheet) -> Void
    @AppStorage(AppConstants.weeklyGoalDefaultsKey) private var weeklyGoal = 0

    private typealias C = GoalsConstants

    var body: some View {
        DSLaneGroup(title: C.sectionTitle) {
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
            Button { onOpen(.all) } label: { DSLaneLink(title: RacesConstants.manageGoals) }
                .buttonStyle(.cardLink)
        }
    }
}

struct GoalLane: View {
    let snapshot: GoalSnapshot

    var body: some View {
        DSLane(title: GoalsText.title(snapshot), detail: GoalsText.subtitle(snapshot), showsChevron: true) {
            if let status = GoalsText.status(snapshot) {
                Text(status.good ? status.text : RacesConstants.attentionMark + status.text)
                    .font(.subheadline)
                    .foregroundStyle(status.good ? BrandColors.dim : BrandColors.attentionText)
            }
        }
    }
}
