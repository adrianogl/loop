import FITReader
import Foundation
import GarminAPI
import Metrics

struct CoursePlane {
    private typealias C = CourseMarksConstants

    private let path: [GarminCoursePoint]
    private let places: [PlanePoint]
    private let projection: PlaneProjection

    init(_ path: [GarminCoursePoint]) {
        let projection = PlaneProjection(lat: path.first?.latitude ?? 0, lon: path.first?.longitude ?? 0)
        self.path = path
        self.projection = projection
        places = path.map { projection.plane(lat: $0.latitude, lon: $0.longitude) }
    }

    func nearest(to coordinate: Coordinate, reach: Double = .infinity, around meters: Double? = nil, shift: Double = .infinity) -> CoursePosition? {
        let place = projection.plane(lat: coordinate.lat, lon: coordinate.lon)
        var best: (position: CoursePosition, score: Double)?
        for index in places.indices.dropFirst() {
            let foot = PlaneProjection.foot(of: place, from: places[index - 1], to: places[index])
            guard foot.offset <= reach else { continue }
            let position = position(foot, before: index)
            let moved = meters.map { abs(position.meters - $0) } ?? 0
            guard moved <= shift else { continue }
            let score = foot.offset + moved * C.passWeight
            if score < best?.score ?? .infinity { best = (position, score) }
        }
        return best?.position
    }

    func passes(near coordinate: Coordinate, reach: Double) -> [CoursePosition] {
        let place = projection.plane(lat: coordinate.lat, lon: coordinate.lon)
        var passes: [CoursePosition] = []
        var isSamePass = false
        for index in places.indices.dropFirst() {
            let foot = PlaneProjection.foot(of: place, from: places[index - 1], to: places[index])
            if foot.offset <= reach {
                let position = position(foot, before: index)
                if !isSamePass {
                    passes.append(position)
                } else if let last = passes.last, position.offset < last.offset {
                    passes[passes.count - 1] = position
                }
            }
            isSamePass = hypot(places[index].x - place.x, places[index].y - place.y) <= reach
        }
        return passes
    }

    private func position(_ foot: PlaneFoot, before index: Int) -> CoursePosition {
        let start = path[index - 1]
        let end = path[index]
        return CoursePosition(
            offset: foot.offset, meters: min(start.distance + foot.fraction * (end.distance - start.distance), end.distance),
            lat: start.latitude + foot.fraction * (end.latitude - start.latitude),
            lon: start.longitude + foot.fraction * (end.longitude - start.longitude)
        )
    }
}
