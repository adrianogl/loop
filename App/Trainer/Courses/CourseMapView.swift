import Charts
import GarminAPI
import MapKit
import Metrics
import SwiftUI

struct CourseMapView: View {
    let points: [GarminCoursePoint]
    let segments: [CourseSegment]

    var body: some View {
        let coordinates = points.map { CLLocationCoordinate2D(latitude: $0.latitude, longitude: $0.longitude) }
        Map(initialPosition: .rect(Self.frame(coordinates)), interactionModes: []) {
            ForEach(Array(Self.pieces(points: points, segments: segments).enumerated()), id: \.offset) { _, piece in
                MapPolyline(coordinates: piece.coordinates)
                    .stroke(CourseConstants.color(for: piece.kind), style: StrokeStyle(lineWidth: CourseConstants.lineWidth(for: piece.kind), lineCap: .round, lineJoin: .round))
            }
            if let arrow {
                Annotation("", coordinate: arrow.coordinate) {
                    Image(systemName: "arrowtriangle.up.fill")
                        .font(.system(size: CourseConstants.arrowSize))
                        .foregroundStyle(BrandColors.onAccent)
                        .rotationEffect(.radians(arrow.angle))
                }
            }
            if let start = coordinates.first {
                Annotation("", coordinate: start) {
                    Circle()
                        .fill(BrandColors.accent)
                        .stroke(BrandColors.onAccent, lineWidth: 2)
                        .frame(width: CourseConstants.markerSize, height: CourseConstants.markerSize)
                }
            }
        }
        .mapStyle(.standard(elevation: .flat, pointsOfInterest: .excludingAll))
        .frame(height: CourseConstants.mapHeight)
        .clipShape(.dsInner)
        .allowsHitTesting(false)
        .accessibilityLabel(CourseText.mapLabel)
    }

    static func pieces(points: [GarminCoursePoint], segments: [CourseSegment]) -> [(kind: CourseSegmentKind, coordinates: [CLLocationCoordinate2D])] {
        var result: [(kind: CourseSegmentKind, coordinates: [CLLocationCoordinate2D])] = []
        for point in points {
            let kind = CourseSegments.segment(at: point.distance, segments)?.kind ?? .flat
            let coordinate = CLLocationCoordinate2D(latitude: point.latitude, longitude: point.longitude)
            if let last = result.last, last.kind == kind {
                result[result.count - 1].coordinates.append(coordinate)
            } else {
                let previous = result.last?.coordinates.last
                result.append((kind, (previous.map { [$0] } ?? []) + [coordinate]))
            }
        }
        return result
    }

    private var arrow: (coordinate: CLLocationCoordinate2D, angle: Double)? {
        guard let total = points.last?.distance, total > 0,
              let index = points.firstIndex(where: { $0.distance >= total * CourseConstants.arrowFraction }), index > 0 else { return nil }
        let from = MKMapPoint(CLLocationCoordinate2D(latitude: points[index - 1].latitude, longitude: points[index - 1].longitude))
        let to = MKMapPoint(CLLocationCoordinate2D(latitude: points[index].latitude, longitude: points[index].longitude))
        let angle = atan2(to.x - from.x, from.y - to.y)
        return (CLLocationCoordinate2D(latitude: points[index].latitude, longitude: points[index].longitude), angle)
    }

    private static func frame(_ points: [CLLocationCoordinate2D]) -> MKMapRect {
        let mapPoints = points.map(MKMapPoint.init)
        guard let first = mapPoints.first else { return .world }
        let rect = mapPoints.dropFirst().reduce(MKMapRect(origin: first, size: MKMapSize(width: 0, height: 0))) { rect, point in
            rect.union(MKMapRect(origin: point, size: MKMapSize(width: 0, height: 0)))
        }
        let padding = WorkoutDetailConstants.routeFramePadding
        return rect.insetBy(dx: -max(rect.width * padding, 1), dy: -max(rect.height * padding, 1))
    }
}

struct CourseAltitudeView: View {
    let points: [GarminCoursePoint]
    let segments: [CourseSegment]
    let kind: CourseKind

    var body: some View {
        let profile = points.compactMap { point in point.altitude.map { (distance: point.distance, meters: $0) } }
        let values = profile.map(\.meters)
        let low = (values.min() ?? 0) - WorkoutDetailConstants.altitudeDomainPadding
        let high = (values.max() ?? 0) + WorkoutDetailConstants.altitudeDomainPadding
        let total = max(points.last?.distance ?? 1, 1)
        VStack(alignment: .leading, spacing: 4) {
            Text(CourseText.altimetry(variation: (values.max() ?? 0) - (values.min() ?? 0), kind: kind))
                .font(.caption2)
                .foregroundStyle(BrandColors.dim)
            Chart(Array(profile.enumerated()), id: \.offset) { _, point in
                AreaMark(x: .value("km", point.distance), yStart: .value("base", low), yEnd: .value("m", point.meters))
                    .foregroundStyle(BrandColors.dim.opacity(CourseConstants.altitudeFillOpacity))
                LineMark(x: .value("km", point.distance), y: .value("m", point.meters))
                    .foregroundStyle(BrandColors.dim)
                    .lineStyle(StrokeStyle(lineWidth: 1.5))
            }
            .chartXScale(domain: 0...total)
            .chartYScale(domain: low...high)
            .chartXAxis(.hidden)
            .chartYAxis(.hidden)
            .frame(height: CourseConstants.altitudeHeight)
            GeometryReader { proxy in
                let gaps = CourseConstants.altitudeBarGap * Double(max(segments.count - 1, 0))
                HStack(spacing: CourseConstants.altitudeBarGap) {
                    ForEach(Array(segments.enumerated()), id: \.offset) { _, segment in
                        Capsule()
                            .fill(CourseConstants.color(for: segment.kind))
                            .frame(width: max((proxy.size.width - gaps) * segment.meters / total, 1))
                    }
                }
            }
            .frame(height: CourseConstants.altitudeBarHeight)
            .accessibilityHidden(true)
        }
    }
}
