import SwiftUI

struct RaceChecklistCard: View {
    let items: [ChecklistItem]

    var body: some View {
        DSLaneGroup(title: RacesText.checklistTitle(items), first: true) {
            ForEach(items) { item in
                DSLane(title: item.title, detail: item.detail) {
                    Text(mark(item.status))
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(color(item.status))
                }
            }
        }
    }

    private func mark(_ status: ChecklistStatus) -> String {
        switch status {
        case .ok: RacesConstants.okMark
        case .attention: RacesConstants.attentionMark + RacesConstants.checklistAttentionMark
        case .missing: RacesConstants.attentionMark + RacesConstants.checklistMissingMark
        }
    }

    private func color(_ status: ChecklistStatus) -> Color {
        switch status {
        case .ok: BrandColors.accent
        case .attention, .missing: BrandColors.attentionText
        }
    }
}
