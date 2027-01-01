import Charts
import SwiftUI

struct CourseAltitudeExplorer: View {
    let model: CourseMapModel
    let scene: CourseMapScene
    let height: CGFloat

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s2) {
            CourseMapReadout(model: model)
            CourseAltitudeChart(
                profile: scene.profile, total: scene.range.upperBound, turns: scene.turns, marks: scene.positions, start: scene.range.lowerBound,
                highlight: model.selected?.place.range?.clamped(to: scene.range),
                levels: model.plan.levels, ticks: CourseMapAxis.ticks(scene.range), height: height
            )
            .chartOverlay { proxy in
                GeometryReader { geometry in
                    if let frame = proxy.plotFrame {
                        CourseAltitudeCursor(model: model, proxy: proxy, plot: geometry[frame])
                    }
                }
            }
            .dynamicTypeSize(...CourseMapPageConstants.largestChartType)
            .modifier(CourseAltitudeAdjusting(model: model))
        }
    }
}

struct CourseMapReadout: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    let model: CourseMapModel

    var body: some View {
        let reading = model.reading
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: DSSpacing.s1))
            : AnyLayout(HStackLayout(spacing: DSSpacing.s2))
        layout {
            Text(reading.map { CourseMapText.position($0.meters) } ?? "").fontWeight(.bold).frame(maxWidth: .infinity, alignment: .leading)
            Text(reading?.segment.map { CourseMapText.terrain($0.kind, grade: $0.grade) } ?? "").fixedSize()
            Text(reading.map { CourseMapText.altitude($0.altitude) } ?? "")
                .foregroundStyle(BrandColors.dim)
                .frame(maxWidth: .infinity, alignment: typeSize.isAccessibilitySize ? .leading : .trailing)
        }
        .font(.subheadline)
        .foregroundStyle(BrandColors.text)
        .monospacedDigit()
        .accessibilityHidden(true)
    }
}

struct CourseAltitudeCursor: View {
    let model: CourseMapModel
    let proxy: ChartProxy
    let plot: CGRect

    private typealias C = CourseMapPageConstants

    var body: some View {
        ZStack(alignment: .topLeading) {
            Rectangle().fill(.clear).contentShape(Rectangle())
                .onTapGesture(perform: select)
                .gesture(HorizontalDragGesture(onMove: select))
            if let reading = model.reading, let x = proxy.position(forX: reading.meters), let y = proxy.position(forY: reading.altitude) {
                Group {
                    Rectangle()
                        .fill(BrandColors.accent)
                        .frame(width: C.cursorLineWidth, height: plot.height)
                        .position(x: plot.minX + x, y: plot.midY)
                    Circle()
                        .fill(BrandColors.accentFill)
                        .stroke(BrandColors.onAccent, lineWidth: C.cursorDotBorder)
                        .frame(width: C.cursorDotSize, height: C.cursorDotSize)
                        .position(x: plot.minX + x, y: plot.minY + y)
                }
                .allowsHitTesting(false)
            }
        }
    }

    private func select(_ location: CGPoint) {
        let x = min(max(location.x - plot.minX, 0), plot.width)
        if let meters = proxy.value(atX: x, as: Double.self) { model.move(to: meters) }
    }
}

struct CourseAltitudeAdjusting: ViewModifier {
    let model: CourseMapModel

    func body(content: Content) -> some View {
        content
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(CourseMapText.altitude)
            .accessibilityValue(model.reading.map(CourseMapText.spoken) ?? "")
            .accessibilityAdjustableAction { direction in
                switch direction {
                case .increment: model.nudge(forward: true)
                case .decrement: model.nudge(forward: false)
                @unknown default: break
                }
            }
    }
}
