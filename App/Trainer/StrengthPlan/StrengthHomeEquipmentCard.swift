import Insights
import SwiftUI

struct StrengthHomeEquipmentCard: View {
    @State private var chosen = TrainerStrengthPrefsStore().load().effectiveHomeEquipment

    private typealias C = StrengthPlanUIConstants

    var body: some View {
        DSLaneGroup(title: StrengthPlanText.homeEquipmentTitle) {
            ForEach(StrengthCatalogConstants.homeEquipmentOptions + [.bodyweight], id: \.self) { equipment in
                item(equipment)
            }
            Text(StrengthPlanText.homeEquipmentHint).font(.footnote).foregroundStyle(BrandColors.dim)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, DSSpacing.s2)
        }
    }

    private func item(_ equipment: StrengthEquipment) -> some View {
        let fixed = equipment == .bodyweight
        let selected = fixed || chosen.contains(equipment)
        return Button {
            TrainerStrengthPrefsStore().toggleHomeEquipment(equipment)
            chosen = TrainerStrengthPrefsStore().load().effectiveHomeEquipment
        } label: {
            DSLane(title: StrengthPlanText.equipmentName(equipment), dimmed: fixed) {
                Text(selected ? C.selectedMark : C.unselectedMark)
                    .font(.subheadline.weight(selected ? .bold : .regular))
                    .foregroundStyle(selected ? BrandColors.text : BrandColors.dim)
            }
        }
        .buttonStyle(.cardLink)
        .disabled(fixed)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}
