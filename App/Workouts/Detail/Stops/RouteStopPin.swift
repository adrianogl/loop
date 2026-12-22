import SwiftUI
import WorkoutAnalysis

struct RouteStopPin: View {
    let stops: [WorkoutStop]

    private typealias C = RouteStopsConstants

    var body: some View {
        let labels = RouteStopsText.pinLabels(stops)
        HStack(spacing: 0) {
            ForEach(Array(stops.enumerated()), id: \.element.number) { index, stop in
                Text(labels[index])
                    .font(BrandFonts.number(C.pinTextSize))
                    .foregroundStyle(Self.isOutlined(stop.reason) ? BrandColors.text : BrandColors.background)
                    .padding(.leading, stops.count > 1 && index == 0 ? DSSpacing.s2 : 0)
                    .padding(.trailing, stops.count > 1 ? DSSpacing.tight : 0)
                    .frame(minWidth: stops.count > 1 ? 0 : C.pinSize, minHeight: C.pinSize)
                    .background(Self.isOutlined(stop.reason) ? BrandColors.background : Self.color(stop.reason))
            }
        }
        .fixedSize()
        .clipShape(Capsule())
        .overlay { Capsule().strokeBorder(border, lineWidth: C.pinBorder) }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(String(format: C.pinAccessibilityFormat, labels.joined(separator: " ")))
    }

    private var border: Color {
        stops.contains { Self.isOutlined($0.reason) } ? BrandColors.text : BrandColors.background
    }

    static func color(_ reason: WorkoutStopReason) -> Color {
        reason == .plannedRest ? BrandColors.fitness : BrandColors.text
    }

    static func isOutlined(_ reason: WorkoutStopReason) -> Bool {
        reason == .unknown
    }
}
