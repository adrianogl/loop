import Charts
import FITReader
import MapKit
import SwiftUI
import WorkoutAnalysis

struct RouteMapView: View {
    let route: [Coordinate]
    let altitude: [(t: Double, meters: Double)]
    var meters: Double?
    var stops: [WorkoutStop] = []
    var savedCourseName: String?
    var onSaveCourse: (() -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            map
            if altitude.count > 1 {
                altitudeChart
            }
            if !stops.isEmpty { RouteStopsList(stops: stops) }
            if let savedCourseName {
                Text(CourseSaveText.alreadySaved(savedCourseName)).font(.footnote).foregroundStyle(BrandColors.dim)
            } else if let onSaveCourse {
                Button(action: onSaveCourse) { DSTextLink(title: CourseSaveText.link, color: BrandColors.text) }
                    .buttonStyle(.plain)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var coordinates: [CLLocationCoordinate2D] {
        route
            .map { CLLocationCoordinate2D(latitude: $0.lat, longitude: $0.lon) }
            .filter { CLLocationCoordinate2DIsValid($0) && !($0.latitude == 0 && $0.longitude == 0) }
    }

    private var map: some View {
        let points = coordinates
        return Map(initialPosition: .rect(Self.frame(points)), interactionModes: []) {
            MapPolyline(coordinates: points)
                .stroke(BrandColors.text, style: StrokeStyle(lineWidth: WorkoutDetailConstants.routeLineWidth, lineCap: .round, lineJoin: .round))
            if let start = points.first {
                Annotation("", coordinate: start) { marker(BrandColors.text) }
            }
            if let end = points.last, points.count > 1 {
                Annotation("", coordinate: end) { marker(BrandColors.dim) }
            }
            ForEach(WorkoutStops.pins(stops), id: \.numbers) { pin in
                Annotation("", coordinate: CLLocationCoordinate2D(latitude: pin.latitude, longitude: pin.longitude)) {
                    RouteStopPin(stops: stops.filter { pin.numbers.contains($0.number) })
                }
            }
        }
        .mapStyle(.standard(elevation: .flat, pointsOfInterest: .excludingAll))
        .frame(height: WorkoutDetailConstants.mapHeight)
        .clipShape(.dsInner)
        .allowsHitTesting(false)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(RouteStopsText.map(stops))
    }

    private func marker(_ color: Color) -> some View {
        Circle()
            .fill(color)
            .stroke(BrandColors.onAccent, lineWidth: 2)
            .frame(width: WorkoutDetailConstants.routeMarkerSize, height: WorkoutDetailConstants.routeMarkerSize)
    }

    private var altitudeChart: some View {
        let values = altitude.map { $0.meters }
        let low = (values.min() ?? 0) - WorkoutDetailConstants.altitudeDomainPadding
        let high = (values.max() ?? 0) + WorkoutDetailConstants.altitudeDomainPadding
        let title = String(format: WorkoutDetailConstants.altitudeFormat, Int((values.max() ?? 0) - (values.min() ?? 0)))
        return VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption2)
                .foregroundStyle(BrandColors.dim)
            Chart {
                ForEach(Array(altitude.enumerated()), id: \.offset) { _, point in
                    AreaMark(
                        x: .value("min", point.t / WorkoutDetailConstants.secondsPerMinute),
                        yStart: .value("base", low),
                        yEnd: .value("m", point.meters)
                    )
                    .foregroundStyle(BrandColors.dim.opacity(WorkoutDetailConstants.altitudeFillOpacity))
                    LineMark(
                        x: .value("min", point.t / WorkoutDetailConstants.secondsPerMinute),
                        y: .value("m", point.meters)
                    )
                    .foregroundStyle(BrandColors.dim)
                    .lineStyle(StrokeStyle(lineWidth: 1))
                }
                ForEach(stops, id: \.number) { stop in
                    if let start = stop.startSeconds {
                        RuleMark(x: .value("parada", start / WorkoutDetailConstants.secondsPerMinute))
                            .foregroundStyle(RouteStopPin.color(stop.reason))
                            .lineStyle(StrokeStyle(lineWidth: RouteStopsConstants.ruleWidth, dash: RouteStopPin.isOutlined(stop.reason) ? RouteStopsConstants.ruleDash : []))
                    }
                }
            }
            .chartYScale(domain: low...high)
            .chartXAxis(.hidden)
            .chartYAxis(.hidden)
            .frame(height: WorkoutDetailConstants.altitudeHeight)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(title)
            if let meters {
                HStack {
                    Text(WorkoutDetailConstants.altitudeStart)
                    Spacer()
                    Text(WorkoutListModel.distanceText(meters))
                }
                .font(.caption2)
                .foregroundStyle(BrandColors.dim)
                .accessibilityHidden(true)
            }
        }
    }

    private static func frame(_ points: [CLLocationCoordinate2D]) -> MKMapRect {
        let mapPoints = points.map(MKMapPoint.init)
        guard let first = mapPoints.first else { return .world }
        var rect = mapPoints.dropFirst().reduce(MKMapRect(origin: first, size: MKMapSize(width: 0, height: 0))) { rect, point in
            rect.union(MKMapRect(origin: point, size: MKMapSize(width: 0, height: 0)))
        }
        let minimum = WorkoutDetailConstants.routeMinimumSpan * MKMapPointsPerMeterAtLatitude(points[0].latitude)
        if rect.width < minimum { rect = rect.insetBy(dx: -(minimum - rect.width) / 2, dy: 0) }
        if rect.height < minimum { rect = rect.insetBy(dx: 0, dy: -(minimum - rect.height) / 2) }
        let padding = WorkoutDetailConstants.routeFramePadding
        return rect.insetBy(dx: -rect.width * padding, dy: -rect.height * padding)
    }
}
