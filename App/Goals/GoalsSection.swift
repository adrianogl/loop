import Storage
import SwiftData
import SwiftUI

struct GoalsSection: View {
    @Query(filter: #Predicate<GoalRecord> { $0.deletedAt == nil }, sort: \GoalRecord.createdAt) private var goals: [GoalRecord]

    private typealias C = GoalsConstants

    var body: some View {
        let active = goals.filter { !$0.archived && $0.goalKind != nil }
        let archived = goals.filter { $0.archived && $0.goalKind != nil }
        DSLaneGroup(title: C.sectionTitle) {
            if active.isEmpty {
                DSLane(title: C.empty, dimmed: true)
            }
            ForEach(active) { goal in row(goal) }
            NavigationLink {
                GoalEditorView(goalId: nil)
            } label: {
                DSLaneLink(title: C.newGoal)
            }
            .buttonStyle(.cardLink)
        }
        Text(C.footer).font(.footnote).foregroundStyle(BrandColors.dim)
        if !archived.isEmpty {
            DSLaneGroup(title: C.archivedTitle) {
                ForEach(archived) { goal in row(goal) }
            }
        }
    }

    private func row(_ goal: GoalRecord) -> some View {
        NavigationLink {
            GoalEditorView(goalId: goal.id)
        } label: {
            DSLane(title: GoalsText.title(goal), detail: [GoalsText.line(goal), C.kindScopes[goal.goalKind ?? .time] ?? ""].joined(separator: C.rowDetailSeparator), showsChevron: true)
        }
        .buttonStyle(.cardLink)
    }
}
