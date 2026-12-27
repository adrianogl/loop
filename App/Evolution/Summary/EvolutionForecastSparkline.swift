import SwiftUI

struct EvolutionForecastSparkline: View {
    let distance: EvolutionDistance

    private typealias C = EvolutionForecastConstants

    var body: some View {
        GeometryReader { proxy in
            let positions = positions(in: proxy.size)
            if let last = positions.last {
                let line = line(positions)
                area(line, from: positions[0].x, to: last.x, bottom: proxy.size.height).fill(BrandColors.fitness.opacity(C.areaOpacity))
                line.stroke(BrandColors.fitness, style: StrokeStyle(lineWidth: C.sparklineWidth, lineJoin: .round))
                Circle().fill(BrandColors.accentFill).frame(width: C.sparklineDot, height: C.sparklineDot).position(last)
            }
        }
        .frame(height: C.sparklineHeight)
        .accessibilityHidden(true)
    }

    private func line(_ positions: [CGPoint]) -> Path {
        Path { path in
            path.move(to: positions[0])
            for (previous, point) in zip(positions, positions.dropFirst()) {
                path.addLine(to: CGPoint(x: point.x, y: previous.y))
                path.addLine(to: point)
            }
        }
    }

    private func area(_ line: Path, from start: CGFloat, to end: CGFloat, bottom: CGFloat) -> Path {
        var path = line
        path.addLine(to: CGPoint(x: end, y: bottom))
        path.addLine(to: CGPoint(x: start, y: bottom))
        path.closeSubpath()
        return path
    }

    private func positions(in size: CGSize) -> [CGPoint] {
        guard distance.points.count > 1, let first = distance.points.first?.date, let last = distance.points.last?.date, last > first else { return [] }
        let domain = EvolutionForecastSeries.scale(distance, includesRules: false).domain
        let duration = last.timeIntervalSince(first)
        let width = size.width - C.sparklineDot / 2
        let height = size.height - C.sparklineInset * 2
        return distance.points.map { point in
            CGPoint(
                x: width * point.date.timeIntervalSince(first) / duration,
                y: C.sparklineInset + height * (point.value - domain.lowerBound) / (domain.upperBound - domain.lowerBound)
            )
        }
    }
}
