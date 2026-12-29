import CoreLocation
import FITReader
import MapKit

struct AppleCourseRouter: CourseRouting {
    var limit = CourseEditorConstants.routeTimeout

    @MainActor
    func path(from: Coordinate, to: Coordinate) async throws -> [Coordinate] {
        let request = MKDirections.Request()
        request.source = Self.item(from)
        request.destination = Self.item(to)
        request.transportType = .walking
        let directions = MKDirections(request: request)
        return try await CourseRouteDeadline<[Coordinate]>.run(limit: limit) { answer in
            directions.calculate { response, error in
                let points = Self.points(response)
                let failure = error ?? CourseRouterError.noRoute
                Task { @MainActor in answer(points.count > 1 ? .success(points) : .failure(failure)) }
            }
        } cancel: {
            directions.cancel()
        }
    }

    private static func points(_ response: MKDirections.Response?) -> [Coordinate] {
        guard let line = response?.routes.first?.polyline else { return [] }
        var points = [CLLocationCoordinate2D](repeating: CLLocationCoordinate2D(), count: line.pointCount)
        line.getCoordinates(&points, range: NSRange(location: 0, length: line.pointCount))
        return points.map { Coordinate(lat: $0.latitude, lon: $0.longitude) }
    }

    private static func item(_ point: Coordinate) -> MKMapItem {
        MKMapItem(location: CLLocation(latitude: point.lat, longitude: point.lon), address: nil)
    }
}
