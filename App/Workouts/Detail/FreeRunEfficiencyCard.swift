import SwiftUI

struct FreeRunEfficiencyCard: View {
    let lanes: [FreeRunLane]

    var body: some View {
        DSLaneGroup {
            ForEach(lanes) { lane in
                if lane.isNumber {
                    DSLane(title: lane.title, detail: lane.detail, value: lane.value)
                } else {
                    DSLane(title: lane.title, detail: lane.detail, value: lane.value, color: BrandColors.dim, style: .text)
                }
            }
        }
    }
}
