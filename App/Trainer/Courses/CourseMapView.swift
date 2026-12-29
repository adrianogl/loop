import GarminAPI
import MapKit
import Metrics
import SwiftUI

struct CourseMapView: View {
    @Environment(\.self) private var environment
    let points: [GarminCoursePoint]
    let segments: [CourseSegment]
    var rest: [GarminCoursePoint] = []
    var turn: GarminCoursePoint?
    var aspect: CGFloat?
    var label = CourseText.mapLabel

    var body: some View {
        let coordinates = points.map(Self.coordinate)
        let restCoordinates = rest.map(Self.coordinate)
        let frame = Self.frame(coordinates + restCoordinates)
        Map(initialPosition: .rect(frame), interactionModes: []) {
            if restCoordinates.count > 1 {
                MapPolyline(coordinates: restCoordinates)
                    .stroke(resolved(BrandColors.intensityModerate), style: StrokeStyle(lineWidth: CourseConstants.restLineWidth, lineCap: .round, lineJoin: .round, dash: CourseConstants.restDash))
            }
            MapPolyline(coordinates: coordinates)
                .stroke(resolved(BrandColors.text), style: StrokeStyle(lineWidth: CourseConstants.casingLineWidth, lineCap: .round, lineJoin: .round))
            ForEach(Array(Self.pieces(points: points, segments: segments).enumerated()), id: \.offset) { _, piece in
                MapPolyline(coordinates: piece.coordinates)
                    .stroke(resolved(CourseConstants.color(for: piece.kind)), style: StrokeStyle(lineWidth: CourseConstants.lineWidth(for: piece.kind), lineCap: .round, lineJoin: .round))
            }
            if let arrow = Self.arrow(points, markers: [points.first, turn].compactMap { $0 }, frame: frame) {
                Annotation("", coordinate: arrow.coordinate) {
                    CourseArrowShape()
                        .fill(BrandColors.accent)
                        .stroke(BrandColors.background, lineWidth: CourseConstants.markerBorder)
                        .frame(width: CourseConstants.arrowWidth, height: CourseConstants.arrowHeight)
                        .rotationEffect(.radians(arrow.angle))
                }
            }
            if let turn {
                Annotation("", coordinate: Self.coordinate(turn)) {
                    Image(systemName: CourseConstants.turnSymbol)
                        .font(.system(size: CourseConstants.turnSymbolSize, weight: .bold))
                        .foregroundStyle(BrandColors.background)
                        .frame(width: CourseConstants.turnMarkerSize, height: CourseConstants.turnMarkerSize)
                        .background(Circle().fill(BrandColors.text).stroke(BrandColors.background, lineWidth: CourseConstants.markerBorder))
                }
            }
            if let start = coordinates.first {
                Annotation("", coordinate: start) {
                    Circle()
                        .fill(BrandColors.accent)
                        .stroke(BrandColors.onAccent, lineWidth: CourseConstants.markerBorder)
                        .frame(width: CourseConstants.markerSize, height: CourseConstants.markerSize)
                }
            }
        }
        .mapStyle(.standard(elevation: .flat, pointsOfInterest: .excludingAll))
        .frame(height: aspect == nil ? CourseConstants.mapHeight : nil)
        .aspectRatio(aspect, contentMode: .fit)
        .clipShape(.dsInner)
        .allowsHitTesting(false)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityAddTraits(.isImage)
    }

    private func resolved(_ color: Color) -> Color {
        Color(color.resolve(in: environment))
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

    private static func coordinate(_ point: GarminCoursePoint) -> CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: point.latitude, longitude: point.longitude)
    }

    private static func arrow(
        _ points: [GarminCoursePoint], markers: [GarminCoursePoint], frame: MKMapRect
    ) -> (coordinate: CLLocationCoordinate2D, angle: Double)? {
        guard let total = points.last?.distance, total > 0 else { return nil }
        let scale = min(CourseConstants.arrowMinimumMapWidth / frame.width, CourseConstants.mapHeight / frame.height)
        let spots = CourseConstants.arrowFractions.compactMap { fraction -> (index: Int, clearance: Double)? in
            guard let index = points.firstIndex(where: { $0.distance >= total * fraction }), index > 0 else { return nil }
            let spot = MKMapPoint(coordinate(points[index]))
            let nearest = markers.map { marker in
                let other = MKMapPoint(coordinate(marker))
                return hypot(other.x - spot.x, other.y - spot.y) * scale
            }.min() ?? .infinity
            return (index, nearest)
        }
        guard let spot = spots.first(where: { $0.clearance >= CourseConstants.arrowClearance }) ?? spots.max(by: { $0.clearance < $1.clearance }) else { return nil }
        let from = MKMapPoint(coordinate(points[spot.index - 1]))
        let to = MKMapPoint(coordinate(points[spot.index]))
        return (coordinate(points[spot.index]), atan2(to.x - from.x, from.y - to.y))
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
