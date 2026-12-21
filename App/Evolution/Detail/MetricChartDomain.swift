import Charts
import SwiftUI

enum MetricChartDomain {
    static let goalPaddingRatio = 0.08

    static func extended(values: [Double], goal: Double?) -> ClosedRange<Double>? {
        guard let goal, let low = values.min(), let high = values.max(), goal < low || goal > high else { return nil }
        let lower = min(low, goal)
        let upper = max(high, goal)
        let padding = (upper - lower) * goalPaddingRatio
        return (lower - padding)...(upper + padding)
    }
}

struct MetricChartYScale: ViewModifier {
    let domain: ClosedRange<Double>?
    let reversed: Bool

    @ViewBuilder
    func body(content: Content) -> some View {
        if let domain {
            content.chartYScale(domain: reversed ? [domain.upperBound, domain.lowerBound] : [domain.lowerBound, domain.upperBound])
        } else {
            content.chartYScale(domain: .automatic(includesZero: false, reversed: reversed))
        }
    }
}
