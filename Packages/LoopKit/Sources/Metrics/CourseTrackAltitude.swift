import Foundation

private typealias C = CourseTrackAltitudeConstants

public enum CourseTrackAltitude {
    public static func isEnough(_ coverage: Double) -> Bool {
        coverage >= C.minimumCoverage - C.coverageSlack
    }

    public static func mayCover(_ path: [CoursePathPoint], track: [RoutePoint]) -> Bool {
        guard let first = track.first else { return false }
        var south = first.lat, north = first.lat, west = first.lon, east = first.lon
        for point in track {
            south = min(south, point.lat)
            north = max(north, point.lat)
            west = min(west, point.lon)
            east = max(east, point.lon)
        }
        let margin = C.boundsMarginMeters / PlaneProjection.metersPerDegree
        let eastMargin = margin / cos(first.lat * .pi / 180)
        let inside = path.map {
            $0.lat >= south - margin && $0.lat <= north + margin && $0.lon >= west - eastMargin && $0.lon <= east + eastMargin
        }
        return isEnough(share(of: path, where: inside))
    }

    public static func match(_ path: [CoursePathPoint], run: [RoutePoint]) -> CourseTrackMatch? {
        guard let origin = path.first, mayCover(path, track: run) else { return nil }
        let projection = PlaneProjection(lat: origin.lat, lon: origin.lon)
        let track = positioned(run, projection: projection)
        let cells = indexed(track)
        let stops = path.enumerated().compactMap { index, point -> TrackStop? in
            let plane = projection.plane(lat: point.lat, lon: point.lon)
            let passages = passages(at: plane, segments: cells[cell(plane.x, plane.y)] ?? [], track: track)
            return passages.isEmpty ? nil : TrackStop(index: index, meters: point.meters, passages: passages)
        }
        var altitudes = [Double?](repeating: nil, count: path.count)
        for (stop, passage) in zip(stops, steadiest(stops)) { altitudes[stop.index] = passage.altitude }
        let coverage = share(of: path, where: altitudes.map { $0 != nil })
        return coverage > 0 ? CourseTrackMatch(coverage: coverage, altitudes: altitudes) : nil
    }

    private static func passages(at point: PlanePoint, segments: [Int], track: [TrackPoint]) -> [TrackPassage] {
        var closest: [TrackPassage] = []
        var lastSegment: Int?
        for segment in segments {
            guard let passage = passage(point, segment: segment, track: track) else { continue }
            if let last = closest.last, lastSegment == segment - 1 {
                if passage.offset < last.offset { closest[closest.count - 1] = passage }
            } else {
                closest.append(passage)
            }
            lastSegment = segment
        }
        return closest
    }

    private static func steadiest(_ stops: [TrackStop]) -> [TrackPassage] {
        guard let first = stops.first else { return [] }
        var chains = [first.passages.map { TrackChain(jumps: 0, offset: $0.offset, previous: 0) }]
        chains.reserveCapacity(stops.count)
        for (before, stop) in zip(stops, stops.dropFirst()) {
            let reach = C.continuationMeters + C.continuationPace * (stop.meters - before.meters)
            let earlier = chains[chains.count - 1]
            chains.append(stop.passages.map { passage in
                best(before.passages.indices.map { index in
                    let isJump = abs(passage.position - before.passages[index].position) > reach
                    return TrackChain(
                        jumps: earlier[index].jumps + (isJump ? 1 : 0), offset: earlier[index].offset + passage.offset, previous: index
                    )
                })
            })
        }
        var chosen = bestIndex(chains[chains.count - 1])
        var result: [TrackPassage] = []
        result.reserveCapacity(stops.count)
        for index in stops.indices.reversed() {
            result.append(stops[index].passages[chosen])
            chosen = chains[index][chosen].previous
        }
        return result.reversed()
    }

    private static func best(_ chains: [TrackChain]) -> TrackChain {
        chains[bestIndex(chains)]
    }

    private static func bestIndex(_ chains: [TrackChain]) -> Int {
        chains.indices.dropFirst().reduce(0) { chains[$1].isBetter(than: chains[$0]) ? $1 : $0 }
    }

    private static func share(of path: [CoursePathPoint], where covered: [Bool]) -> Double {
        var total = 0.0
        var reached = 0.0
        for index in path.indices.dropFirst() {
            let meters = path[index].meters - path[index - 1].meters
            total += meters
            reached += meters * (covered[index - 1] ? 0.5 : 0) + meters * (covered[index] ? 0.5 : 0)
        }
        return total > 0 ? reached / total : 0
    }

    private static func positioned(_ run: [RoutePoint], projection: PlaneProjection) -> [TrackPoint] {
        var track: [TrackPoint] = []
        track.reserveCapacity(run.count)
        for point in run {
            guard let altitude = point.altitude, altitude.isFinite else { continue }
            let plane = projection.plane(lat: point.lat, lon: point.lon)
            let position = track.last.map { $0.position + hypot(plane.x - $0.plane.x, plane.y - $0.plane.y) } ?? 0
            track.append(TrackPoint(plane: plane, altitude: altitude, position: position))
        }
        return track
    }

    private static func indexed(_ track: [TrackPoint]) -> [TrackCell: [Int]] {
        var cells: [TrackCell: [Int]] = [:]
        for index in track.indices.dropLast() {
            guard track[index + 1].position - track[index].position <= C.maximumGapMeters else { continue }
            let start = track[index].plane
            let end = track[index + 1].plane
            let low = cell(min(start.x, end.x) - C.reachMeters, min(start.y, end.y) - C.reachMeters)
            let high = cell(max(start.x, end.x) + C.reachMeters, max(start.y, end.y) + C.reachMeters)
            for column in low.column...high.column {
                for row in low.row...high.row {
                    cells[TrackCell(column: column, row: row), default: []].append(index)
                }
            }
        }
        return cells
    }

    private static func cell(_ x: Double, _ y: Double) -> TrackCell {
        TrackCell(column: Int((x / C.cellMeters).rounded(.down)), row: Int((y / C.cellMeters).rounded(.down)))
    }

    private static func passage(_ point: PlanePoint, segment: Int, track: [TrackPoint]) -> TrackPassage? {
        let start = track[segment]
        let end = track[segment + 1]
        let foot = PlaneProjection.foot(of: point, from: start.plane, to: end.plane)
        guard foot.offset <= C.reachMeters else { return nil }
        return TrackPassage(
            offset: foot.offset,
            position: start.position + foot.fraction * (end.position - start.position),
            altitude: start.altitude + foot.fraction * (end.altitude - start.altitude)
        )
    }
}
