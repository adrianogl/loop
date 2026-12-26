import SwiftUI

struct WorkoutBarShape: Shape {
    var isOpen = false
    var inset: CGFloat = 0

    func path(in rect: CGRect) -> Path {
        let frame = CGRect(x: rect.minX + inset, y: rect.minY + inset, width: max(rect.width - inset * 2, 0), height: max(rect.height - inset, 0))
        let radius = min(WorkoutBarConstants.barRadius, frame.width / 2, frame.height)
        var path = Path()
        path.move(to: CGPoint(x: frame.minX, y: frame.maxY))
        path.addArc(tangent1End: CGPoint(x: frame.minX, y: frame.minY), tangent2End: CGPoint(x: frame.midX, y: frame.minY), radius: radius)
        path.addArc(tangent1End: CGPoint(x: frame.maxX, y: frame.minY), tangent2End: CGPoint(x: frame.maxX, y: frame.maxY), radius: radius)
        path.addLine(to: CGPoint(x: frame.maxX, y: frame.maxY))
        if !isOpen { path.closeSubpath() }
        return path
    }
}

struct WorkoutBarMark: View {
    let fit: TargetFit
    let isPause: Bool

    private typealias C = WorkoutBarConstants

    var body: some View {
        switch fit {
        case .above: outline(dash: [])
        case .below: outline(dash: C.borderDash)
        case .onTarget, .none: WorkoutBarShape().fill(BrandColors.text.opacity(isPause ? C.pauseOpacity : C.onTargetOpacity))
        }
    }

    private func outline(dash: [CGFloat]) -> some View {
        WorkoutBarShape(isOpen: true, inset: C.borderWidth / 2)
            .stroke(BrandColors.accent, style: StrokeStyle(lineWidth: C.borderWidth, dash: dash))
    }
}

struct WorkoutBarLegend: View {
    let items: [WorkoutBarLegendItem]

    private typealias C = WorkoutBarConstants

    var body: some View {
        DSFlowLayout(spacing: DSSpacing.s4) {
            ForEach(items, id: \.text) { item in
                HStack(spacing: DSSpacing.tight) {
                    swatch(item.mark).frame(width: C.legendSwatch, height: C.legendSwatch)
                    Text(item.text).font(.caption).foregroundStyle(BrandColors.dim)
                }
                .accessibilityElement(children: .combine)
            }
        }
    }

    @ViewBuilder
    private func swatch(_ mark: WorkoutBarLegendItem.Mark) -> some View {
        let shape = RoundedRectangle(cornerRadius: C.legendRadius, style: .continuous)
        switch mark {
        case .onTarget: shape.fill(BrandColors.text.opacity(C.onTargetOpacity))
        case .pause: shape.fill(BrandColors.text.opacity(C.pauseOpacity))
        case .above: shape.strokeBorder(BrandColors.accent, lineWidth: C.borderWidth)
        case .below: shape.strokeBorder(BrandColors.accent, style: StrokeStyle(lineWidth: C.borderWidth, dash: C.borderDash))
        }
    }
}
