import SwiftUI

struct WorkoutGoalCard: View {
    let entries: [WorkoutGoalEntry]

    private typealias C = WorkoutGoalConstants

    var body: some View {
        DSLaneGroup {
            ForEach(entries) { entry in
                DSLane(title: String(format: C.titleFormat, entry.title), detail: detail(entry)) {
                    if let verdict = entry.verdict {
                        Text(verdict)
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(entry.good ? BrandColors.ready : BrandColors.attentionText)
                    } else {
                        DSStateBadge(tone: entry.good ? .good : .attention, text: entry.status)
                    }
                }
            }
        }
    }

    private func detail(_ entry: WorkoutGoalEntry) -> String {
        entry.summary ?? entry.lines.joined(separator: C.lineSeparator)
    }
}
