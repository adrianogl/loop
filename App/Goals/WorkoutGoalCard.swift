import SwiftUI

struct WorkoutGoalCard: View {
    let entries: [WorkoutGoalEntry]
    var showsLabel = true

    var body: some View {
        DSLaneGroup(title: showsLabel ? WorkoutGoalConstants.cardTitle : nil, first: true) {
            ForEach(entries) { entry in
                DSLane(title: entry.title, detail: entry.lines.joined(separator: WorkoutGoalConstants.lineSeparator)) {
                    DSStateBadge(tone: entry.good ? .good : .attention, text: entry.status)
                }
            }
        }
    }
}
