import Insights
import SwiftUI

struct TrainerHillsCard: View {
    @Binding var isOn: Bool
    let focus: TrainerFocus?

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s2) {
            DSLaneGroup {
                DSLaneToggle(title: TrainerHillsText.toggle, isOn: $isOn)
            }
            Text(TrainerHillsText.caption(focus: focus, isOn: isOn))
                .font(.caption).foregroundStyle(BrandColors.dim).fixedSize(horizontal: false, vertical: true)
        }
    }
}
