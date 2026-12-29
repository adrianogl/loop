import GarminAPI
import MapKit
import Metrics
import SwiftUI

struct CourseMapView: View {
    @Environment(\.self) private var environment
    @State private var size = CGSize(width: CourseConstants.arrowMinimumMapWidth, height: CourseConstants.mapHeight)
    let points: [GarminCoursePoint]
    let segments: [CourseSegment]
    var rest: [GarminCoursePoint] = []
    var turn: GarminCoursePoint?
    var finish: GarminCoursePoint?
    var stop: GarminCoursePoint?
    var hill: [GarminCoursePoint] = []
    var marks: [CourseMark] = []
    var showsArrow = true
    var framesRest = false
    var aspect: CGFloat?
    var label = CourseText.mapLabel

    var body: some View {
        let coordinates = points.map(Self.coordinate)
        let restCoordinates = rest.map(Self.coordinate)
        let frame = Self.frame(hill.isEmpty || framesRest ? coordinates + restCoordinates : coordinates)
        let scale = min(size.width / frame.width, size.height / frame.height)
        let arrow = showsArrow ? Self.arrow(points, markers: markers(coordinates), crossings: spots(of: .crossing), scale: scale) : nil
        let covers = [
            arrow.map { CourseMapCover(coordinate: $0.coordinate, points: CourseConstants.arrowCrossingClearance) },
            turn.map { CourseMapCover(coordinate: Self.coordinate($0), points: CourseConstants.turnCrossingClearance) },
            finish.map { CourseMapCover(coordinate: Self.coordinate($0), points: CourseConstants.turnCrossingClearance) },
            stop.map { CourseMapCover(coordinate: Self.coordinate($0), points: CourseConstants.startCrossingClearance) },
            coordinates.first.map { CourseMapCover(coordinate: $0, points: CourseConstants.startCrossingClearance) },
        ].compactMap { $0 }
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
            if hill.count > 1 {
                MapPolyline(coordinates: hill.map(Self.coordinate))
                    .stroke(resolved(BrandColors.accent), style: StrokeStyle(lineWidth: CourseConstants.mapClimbLineWidth, lineCap: .round, lineJoin: .round))
            }
            if let arrow {
                Annotation("", coordinate: arrow.coordinate) {
                    CourseArrowShape()
                        .fill(BrandColors.accent)
                        .stroke(BrandColors.background, lineWidth: CourseConstants.markerBorder)
                        .frame(width: CourseConstants.arrowWidth, height: CourseConstants.arrowHeight)
                        .rotationEffect(.radians(arrow.angle))
                }
            }
            CourseMarkAnnotations(marks: Self.marks(marks, clearOf: covers, scale: scale))
            if let turn {
                Annotation("", coordinate: Self.coordinate(turn)) {
                    CourseTurnMarker()
                }
            }
            if let stop {
                Annotation("", coordinate: Self.coordinate(stop)) {
                    CourseStopMarker()
                }
            }
            if let finish {
                Annotation("", coordinate: Self.coordinate(finish)) {
                    CourseFinishMarker()
                }
            }
            if let start = coordinates.first {
                Annotation("", coordinate: start) {
                    CourseStartMarker()
                }
            }
        }
        .mapStyle(.standard(elevation: .flat, pointsOfInterest: .excludingAll))
        .frame(height: aspect == nil ? CourseConstants.mapHeight : nil)
        .aspectRatio(aspect, contentMode: .fit)
        .onGeometryChange(for: CGSize.self) { $0.size } action: { size = $0 }
        .clipShape(.dsInner)
        .allowsHitTesting(false)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityAddTraits(.isImage)
    }

    private func markers(_ coordinates: [CLLocationCoordinate2D]) -> [CLLocationCoordinate2D] {
        [coordinates.first, turn.map(Self.coordinate), finish.map(Self.coordinate), stop.map(Self.coordinate)].compactMap { $0 } + spots(of: .water)
    }

    private func spots(of kind: CourseMarkKind) -> [CLLocationCoordinate2D] {
        marks.filter { $0.kind == kind }.map { CLLocationCoordinate2D(latitude: $0.lat, longitude: $0.lon) }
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
        _ points: [GarminCoursePoint], markers: [CLLocationCoordinate2D], crossings: [CLLocationCoordinate2D], scale: Double
    ) -> (coordinate: CLLocationCoordinate2D, angle: Double)? {
        guard let total = points.last?.distance, total > 0 else { return nil }
        let spots = CourseConstants.arrowFractions.compactMap { fraction -> (index: Int, clearance: Double, fromCrossings: Double)? in
            guard let index = points.firstIndex(where: { $0.distance >= total * fraction }), index > 0 else { return nil }
            let spot = MKMapPoint(coordinate(points[index]))
            return (index, clearance(spot, markers) * scale, clearance(spot, crossings) * scale)
        }
        let open = spots.filter { $0.clearance >= CourseConstants.arrowClearance }
        guard let spot = open.first(where: { $0.fromCrossings >= CourseConstants.arrowClearance })
            ?? open.max(by: { $0.fromCrossings < $1.fromCrossings }) ?? spots.max(by: { $0.clearance < $1.clearance })
        else { return nil }
        let from = MKMapPoint(coordinate(points[spot.index - 1]))
        let to = MKMapPoint(coordinate(points[spot.index]))
        return (coordinate(points[spot.index]), atan2(to.x - from.x, from.y - to.y))
    }

    static func marks(_ marks: [CourseMark], clearOf covers: [CourseMapCover], scale: Double) -> [CourseMark] {
        marks.filter { mark in
            guard mark.kind == .crossing else { return true }
            let place = CLLocationCoordinate2D(latitude: mark.lat, longitude: mark.lon)
            return covers.allSatisfy { clearance(MKMapPoint(place), [$0.coordinate]) * scale >= $0.points }
        }
    }

    private static func clearance(_ spot: MKMapPoint, _ markers: [CLLocationCoordinate2D]) -> Double {
        markers.map { marker in
            let other = MKMapPoint(marker)
            return hypot(other.x - spot.x, other.y - spot.y)
        }.min() ?? .infinity
    }

    static func frame(_ points: [CLLocationCoordinate2D]) -> MKMapRect {
        let mapPoints = points.map(MKMapPoint.init)
        guard let first = mapPoints.first else { return .world }
        let rect = mapPoints.dropFirst().reduce(MKMapRect(origin: first, size: MKMapSize(width: 0, height: 0))) { rect, point in
            rect.union(MKMapRect(origin: point, size: MKMapSize(width: 0, height: 0)))
        }
        let padding = WorkoutDetailConstants.routeFramePadding
        return rect.insetBy(dx: -max(rect.width * padding, 1), dy: -max(rect.height * padding, 1))
    }
}

struct CourseTurnMarker: View {
    var body: some View {
        Image(systemName: CourseConstants.turnSymbol)
            .font(.system(size: CourseConstants.turnSymbolSize, weight: .bold))
            .foregroundStyle(BrandColors.background)
            .frame(width: CourseConstants.turnMarkerSize, height: CourseConstants.turnMarkerSize)
            .background(Circle().fill(BrandColors.text).stroke(BrandColors.background, lineWidth: CourseConstants.markerBorder))
    }
}

struct CourseFinishMarker: View {
    var body: some View {
        Image(systemName: CourseConstants.finishSymbol)
            .font(.system(size: CourseConstants.finishSymbolSize, weight: .bold))
            .foregroundStyle(BrandColors.background)
            .frame(width: CourseConstants.finishMarkerSize, height: CourseConstants.finishMarkerSize)
            .background(Circle().fill(BrandColors.text).stroke(BrandColors.background, lineWidth: CourseConstants.markerBorder))
            .accessibilityLabel(CourseText.finishLabel)
    }
}

struct CourseStopMarker: View {
    var body: some View {
        Circle()
            .fill(BrandColors.background)
            .stroke(BrandColors.text, lineWidth: CourseConstants.stopMarkerBorder)
            .frame(width: CourseConstants.stopMarkerSize, height: CourseConstants.stopMarkerSize)
    }
}

struct CourseStartMarker: View {
    var body: some View {
        Circle()
            .fill(BrandColors.accent)
            .stroke(BrandColors.onAccent, lineWidth: CourseConstants.markerBorder)
            .frame(width: CourseConstants.markerSize, height: CourseConstants.markerSize)
    }
}
