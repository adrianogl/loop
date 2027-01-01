import Charts
import GarminAPI
import Metrics
import SwiftUI

struct CourseAltitudeView: View {
    @State private var width: CGFloat = 0
    let profile: [CourseProfilePoint]
    let segments: [CourseSegment]
    let total: Double
    let title: String
    var turns: [Double] = []
    var marks = CourseMarkPositions()
    var label: String?
    var fast: CourseFastPart?

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption2)
                .foregroundStyle(BrandColors.dim)
                .fixedSize(horizontal: false, vertical: true)
            CourseAltitudeChart(profile: profile, total: total, turns: turns, marks: marks, fast: fast)
            terrain
            if let fast { parts(fast) }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label ?? title)
    }

    private func parts(_ fast: CourseFastPart) -> some View {
        let share = min(max(fast.startMeters / max(total, 1), 0), 1)
        let isLate = share > CourseConstants.latePartShare
        return ZStack(alignment: .leading) {
            if !fast.isStrides { Text(CourseFastText.warmup).frame(maxWidth: .infinity, alignment: .leading) }
            Text(CourseFastText.label(fast))
                .padding(.leading, isLate ? 0 : width * share)
                .frame(maxWidth: .infinity, alignment: isLate ? .trailing : .leading)
        }
        .font(.caption2)
        .foregroundStyle(BrandColors.dim)
        .lineLimit(1)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
    }

    private var terrain: some View {
        let stretches = Self.stretches(segments)
        return GeometryReader { proxy in
            let count = Double(max(stretches.count - 1, 0))
            let gap = count > 0 ? min(CourseConstants.altitudeBarGap, proxy.size.width * CourseConstants.altitudeBarGapShare / count) : 0
            HStack(spacing: gap) {
                ForEach(Array(stretches.enumerated()), id: \.offset) { _, stretch in
                    Capsule()
                        .fill(CourseConstants.color(for: stretch.kind))
                        .frame(width: max((proxy.size.width - gap * count) * stretch.meters / max(total, 1), 0))
                }
            }
        }
        .frame(height: CourseConstants.altitudeBarHeight)
    }

    private static func stretches(_ segments: [CourseSegment]) -> [(kind: CourseSegmentKind, meters: Double)] {
        segments.reduce(into: []) { result, segment in
            if let last = result.indices.last, result[last].kind == segment.kind {
                result[last].meters += segment.meters
            } else {
                result.append((segment.kind, segment.meters))
            }
        }
    }
}

struct CourseAltitudeChart: View {
    let profile: [CourseProfilePoint]
    let total: Double
    var turns: [Double] = []
    var marks = CourseMarkPositions()
    var fast: CourseFastPart?
    var start = 0.0
    var highlight: ClosedRange<Double>?
    var levels: [Double] = []
    var ticks: [Double] = []
    var height = CourseConstants.altitudeHeight

    var body: some View {
        let values = profile.map(\.altitude)
        let low = (values.min() ?? 0) - WorkoutDetailConstants.altitudeDomainPadding
        let high = (values.max() ?? 0) + WorkoutDetailConstants.altitudeDomainPadding
        Chart {
            if let fast {
                RectangleMark(
                    xStart: .value("km", fast.startMeters), xEnd: .value("km", fast.endMeters), yStart: .value("m", low), yEnd: .value("m", high)
                )
                .foregroundStyle(BrandColors.accentFill.opacity(CourseConstants.fastFillOpacity))
            }
            if let highlight {
                RectangleMark(
                    xStart: .value("km", highlight.lowerBound), xEnd: .value("km", highlight.upperBound), yStart: .value("m", low), yEnd: .value("m", high)
                )
                .foregroundStyle(BrandColors.accentFill.opacity(CourseMapPageConstants.highlightOpacity))
            }
            ForEach(Array(profile.enumerated()), id: \.offset) { _, point in
                AreaMark(x: .value("km", point.meters), yStart: .value("base", low), yEnd: .value("m", point.altitude))
                    .foregroundStyle(BrandColors.dim.opacity(CourseConstants.altitudeFillOpacity))
                LineMark(x: .value("km", point.meters), y: .value("m", point.altitude))
                    .foregroundStyle(BrandColors.dim)
                    .lineStyle(StrokeStyle(lineWidth: 1.5))
            }
            ForEach(marks.crossings, id: \.self) { meters in
                RuleMark(x: .value("km", meters), yStart: .value("base", low), yEnd: .value("m", low + (high - low) * CourseMarksConstants.crossingLineShare))
                    .foregroundStyle(BrandColors.dim)
                    .lineStyle(StrokeStyle(lineWidth: CourseMarksConstants.crossingLineWidth))
            }
            ForEach(marks.water, id: \.self) { meters in
                RuleMark(x: .value("km", meters))
                    .foregroundStyle(BrandColors.fitness)
                    .lineStyle(StrokeStyle(lineWidth: CourseMarksConstants.waterLineWidth))
            }
            ForEach(turns.count > CourseConstants.maximumMarkedTurns ? [] : turns, id: \.self) { turn in
                RuleMark(x: .value("km", turn))
                    .foregroundStyle(BrandColors.text)
                    .lineStyle(StrokeStyle(lineWidth: CourseConstants.turnLineWidth))
            }
        }
        .chartXScale(domain: start...max(total, start + 1))
        .chartYScale(domain: low...high)
        .chartXAxis {
            AxisMarks(values: ticks) { value in
                AxisValueLabel(anchor: anchor(value.index), collisionResolution: .disabled, horizontalSpacing: 0) {
                    if let meters = value.as(Double.self) {
                        Text(CourseMapText.tick(meters, isLast: value.index == ticks.count - 1))
                            .font(.caption)
                            .foregroundStyle(BrandColors.dim)
                            .fixedSize()
                            .frame(width: isInner(value.index) ? CourseMapPageConstants.tickWidth : nil)
                            .offset(x: isInner(value.index) ? -CourseMapPageConstants.tickWidth / 2 : 0)
                    }
                }
            }
        }
        .chartYAxis {
            AxisMarks(position: .leading, values: levels) { value in
                AxisValueLabel {
                    if let altitude = value.as(Double.self) {
                        Text(CourseMapText.altitude(altitude)).font(.caption).monospacedDigit().foregroundStyle(BrandColors.dim)
                    }
                }
            }
        }
        .chartXAxis(ticks.isEmpty ? .hidden : .visible)
        .chartYAxis(levels.isEmpty ? .hidden : .visible)
        .frame(height: height)
    }

    private func anchor(_ index: Int) -> UnitPoint {
        index == ticks.count - 1 ? .topTrailing : .topLeading
    }

    private func isInner(_ index: Int) -> Bool {
        index < ticks.count - 1 && ticks[index] > start
    }
}

extension CourseAltitudeView {
    init(points: [GarminCoursePoint], segments: [CourseSegment], kind: CourseKind, marks: CourseMarkPositions = CourseMarkPositions()) {
        let profile = points.compactMap { point in point.altitude.map { CourseProfilePoint(meters: point.distance, altitude: $0) } }
        let values = profile.map(\.altitude)
        self.init(
            profile: profile, segments: segments, total: points.last?.distance ?? 1,
            title: CourseText.altimetry(variation: (values.max() ?? 0) - (values.min() ?? 0), kind: kind),
            marks: marks
        )
    }
}
