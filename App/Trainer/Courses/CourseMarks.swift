import FITReader
import Foundation
import GarminAPI
import Metrics

enum CourseMarks {
    private typealias C = CourseMarksConstants

    static func suggested(path: [GarminCoursePoint], crossings: [Coordinate]) -> [CourseMark] {
        let plane = CoursePlane(path)
        let near = crossings
            .compactMap { plane.nearest(to: $0, reach: C.crossingReachMeters) }
            .sorted { $0.meters < $1.meters }
        let spaced = near.reduce(into: [CoursePosition]()) { kept, position in
            let place = Coordinate(lat: position.lat, lon: position.lon)
            let isTaken = kept.contains { CourseEditorGeometry.meters(Coordinate(lat: $0.lat, lon: $0.lon), place) < C.crossingSpacingMeters }
            if !isTaken { kept.append(position) }
        }
        return spaced.map { mark(.crossing, at: $0) }
    }

    static func placed(_ kind: CourseMarkKind, near coordinate: Coordinate, on path: [GarminCoursePoint], reach: Double) -> CourseMark? {
        CoursePlane(path).nearest(to: coordinate, reach: reach).map { mark(kind, at: $0) }
    }

    static func moved(_ marks: [CourseMark], to path: [GarminCoursePoint]) -> [CourseMark] {
        let plane = CoursePlane(path)
        return marks.compactMap { mark in
            plane.nearest(to: coordinate(mark), reach: C.movedReachMeters, around: mark.meters).map { self.mark(mark.kind, at: $0, id: mark.id) }
        }
    }

    static func stored(_ marks: [CourseMark], on path: [GarminCoursePoint], kind: CourseKind) -> [CourseMark] {
        let plane = CoursePlane(path)
        let total = path.last?.distance ?? 0
        return marks.compactMap { mark in
            let position = plane.nearest(to: coordinate(mark), around: mark.meters, shift: C.storedShiftMeters)
                ?? plane.nearest(to: coordinate(mark), around: mark.meters)
            var stored = position.map { self.mark(mark.kind, at: $0, id: mark.id) }
            if kind == .loop, let meters = stored?.meters, total - meters < C.sameSpotMeters { stored?.meters = 0 }
            return stored
        }.sorted { $0.meters < $1.meters }
    }

    static func passes(_ marks: [CourseMark], on path: [GarminCoursePoint]) -> [CourseMarkPasses] {
        guard !marks.isEmpty else { return [] }
        let plane = CoursePlane(path)
        return marks.map { mark in
            let meters = plane.passes(near: coordinate(mark), reach: C.passReachMeters).map(\.meters)
            return CourseMarkPasses(mark: mark, meters: meters.isEmpty ? [mark.meters] : meters)
        }
    }

    static func positions(_ passes: [CourseMarkPasses], on route: CourseRoute) -> CourseMarkPositions {
        positions(passes) { positions(of: $0, on: route) }
    }

    static func positions(_ passes: [CourseMarkPasses]) -> CourseMarkPositions {
        positions(passes) { apart($0.meters) }
    }

    static func positions(of passes: CourseMarkPasses, on route: CourseRoute) -> [Double] {
        apart(passes.meters.flatMap(route.positions))
    }

    private static func apart(_ meters: [Double]) -> [Double] {
        meters.sorted().reduce(into: []) { kept, meters in
            if let last = kept.last, meters - last < C.samePlaceMeters { return }
            kept.append(meters)
        }
    }

    private static func positions(_ passes: [CourseMarkPasses], of meters: (CourseMarkPasses) -> [Double]) -> CourseMarkPositions {
        func positions(_ kind: CourseMarkKind) -> [Double] {
            passes.filter { $0.mark.kind == kind }.flatMap(meters).sorted()
        }
        return CourseMarkPositions(water: positions(.water), crossings: positions(.crossing))
    }

    static func coordinate(_ mark: CourseMark) -> Coordinate {
        Coordinate(lat: mark.lat, lon: mark.lon)
    }

    private static func mark(_ kind: CourseMarkKind, at position: CoursePosition, id: String = UUID().uuidString) -> CourseMark {
        CourseMark(id: id, kind: kind, meters: position.meters, lat: position.lat, lon: position.lon)
    }
}
