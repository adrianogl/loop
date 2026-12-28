import SwiftUI

struct ForecastLanes: View {
    let lanes: [ForecastLane]

    var body: some View {
        ForEach(lanes) { lane in
            switch lane.style {
            case .number: DSLane(title: lane.title, value: lane.value)
            case .phrase: DSLane(title: lane.title, value: lane.value, style: .strong)
            case .record: DSLane(title: lane.title, value: lane.value, color: BrandColors.record, style: .strong)
            case .missing: DSLane(title: lane.title, value: lane.value, color: BrandColors.dim, style: .text)
            }
        }
    }
}
