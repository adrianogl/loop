import SwiftUI

struct EvolutionSparkline: View {
    let data: EvolutionSparklineData

    private typealias C = EvolutionBlockConstants

    var body: some View {
        GeometryReader { proxy in
            let positions = EvolutionForecastSeries.positions(data, in: proxy.size)
            if let first = positions.first, let last = positions.last {
                let line = EvolutionForecastSeries.curve(positions)
                area(line, from: first.x, to: last.x, bottom: proxy.size.height).fill(BrandColors.fitness.opacity(EvolutionForecastConstants.areaOpacity))
                line.stroke(BrandColors.fitness, style: StrokeStyle(lineWidth: C.sparklineLineWidth, lineJoin: .round))
                Circle().fill(BrandColors.accentFill).frame(width: C.sparklineDot, height: C.sparklineDot).position(last)
            }
        }
        .frame(height: C.sparklineHeight)
        .accessibilityHidden(true)
    }

    private func area(_ line: Path, from start: CGFloat, to end: CGFloat, bottom: CGFloat) -> Path {
        var path = line
        path.addLine(to: CGPoint(x: end, y: bottom))
        path.addLine(to: CGPoint(x: start, y: bottom))
        path.closeSubpath()
        return path
    }
}
