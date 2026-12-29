import FITReader

extension CourseEditorModel {
    private typealias C = CourseEditorConstants

    var selectedPoint: Int? {
        guard case .point(let id) = selection else { return nil }
        return id
    }

    func isStart(_ id: Int) -> Bool {
        taps.first?.id == id
    }

    var selectedIsFreehand: Bool? {
        switch selection {
        case .leg(let id, _): taps.first { $0.id == id }?.isFreehand
        case .closing: taps.last?.closesFreehand
        case .point, nil: nil
        }
    }

    var selectedLegFailed: Bool { selectedLeg?.isStraight == true }

    var canSplitSelection: Bool {
        switch selection {
        case .leg(let id, _): !drawing.isStale(id) && taps.contains { $0.id == id && $0.leg != nil }
        case .closing: taps.last?.closing != nil
        case .point, nil: false
        }
    }

    var selectedLegMeters: Double? {
        selectedLeg.map { CourseEditorGeometry.measured($0.points).last?.distance ?? 0 }
    }

    var selectedKilometer: Double? {
        switch selection {
        case .point(let id):
            drawing.index(of: id).map { meters(before: $0 + 1) }
        case .leg(let id, let place):
            drawing.index(of: id).map { meters(before: $0) + meters(on: taps[$0].leg, to: place) }
        case .closing(let place):
            meters(before: taps.count) + meters(on: taps.last?.closing, to: place)
        case nil: nil
        }
    }

    var highlight: CourseEditorHighlight? {
        guard var highlight = selectionHighlight else { return nil }
        let marked = [path.first, kind == .loop ? nil : path.last].compactMap { $0 }.map { Coordinate(lat: $0.latitude, lon: $0.longitude) }
        highlight.ends.removeAll { end in marked.contains { CourseEditorGeometry.meters($0, end) < C.sameSpotMeters } }
        return highlight
    }

    private var selectionHighlight: CourseEditorHighlight? {
        switch selection {
        case .point(let id):
            guard let index = drawing.index(of: id) else { return nil }
            return pointHighlight(index)
        case .leg(let id, _):
            guard let index = drawing.index(of: id), index > 0 else { return nil }
            return CourseEditorHighlight(legs: [taps[index].leg?.points ?? []], ends: [drawing.place(at: index - 1), drawing.place(at: index)])
        case .closing:
            guard let last = taps.indices.last else { return nil }
            return CourseEditorHighlight(legs: [taps[last].closing?.points ?? []], ends: [drawing.place(at: last), drawing.place(at: 0)])
        case nil: return nil
        }
    }

    func found(near place: Coordinate, metersPerPoint: Double) -> CourseEditorSelection? {
        let points = taps.indices
            .map { (id: taps[$0].id, meters: CourseEditorGeometry.meters(drawing.place(at: $0), place)) }
            .filter { $0.meters <= metersPerPoint * C.pointReach }
        if let nearest = points.min(by: { $0.meters < $1.meters }) { return .point(nearest.id) }
        var legs = taps.dropFirst().compactMap { tap in hit(tap.leg, near: place, metersPerPoint: metersPerPoint).map { (CourseEditorSelection.leg(tap.id, at: $0.place), $0.meters) } }
        if kind == .loop, let closing = hit(taps.last?.closing, near: place, metersPerPoint: metersPerPoint) {
            legs.append((.closing(at: closing.place), closing.meters))
        }
        return legs.min { $0.1 < $1.1 }?.0
    }

    private var selectedLeg: CourseEditorLeg? {
        switch selection {
        case .leg(let id, _): taps.first { $0.id == id }?.leg
        case .closing: taps.last?.closing
        case .point, nil: nil
        }
    }

    private func pointHighlight(_ index: Int) -> CourseEditorHighlight {
        let place = dragged ?? drawing.place(at: index)
        var highlight = CourseEditorHighlight(point: place)
        func add(_ leg: CourseEditorLeg?, to neighbor: Int) {
            let end = drawing.place(at: neighbor)
            highlight.ends.append(end)
            highlight.legs.append(dragged == nil ? leg?.points ?? [] : [place, end])
        }
        if index > 0 { add(taps[index].leg, to: index - 1) }
        if index < taps.count - 1 { add(taps[index + 1].leg, to: index + 1) }
        if kind == .loop, taps.count > 1 {
            if index == 0 { add(taps.last?.closing, to: taps.count - 1) }
            if index == taps.count - 1 { add(taps.last?.closing, to: 0) }
        }
        return highlight
    }

    private func hit(_ leg: CourseEditorLeg?, near place: Coordinate, metersPerPoint: Double) -> (place: Coordinate, meters: Double)? {
        guard let leg, leg.points.count > 1 else { return nil }
        return CoursePlane(CourseEditorGeometry.measured(leg.points)).nearest(to: place, reach: metersPerPoint * C.legReach)
            .map { (Coordinate(lat: $0.lat, lon: $0.lon), $0.offset) }
    }

    private func meters(before index: Int) -> Double {
        CourseEditorGeometry.measured(CourseEditorGeometry.drawn(Array(taps.prefix(index)))).last?.distance ?? 0
    }

    private func meters(on leg: CourseEditorLeg?, to place: Coordinate) -> Double {
        guard let leg, leg.points.count > 1 else { return 0 }
        return CoursePlane(CourseEditorGeometry.measured(leg.points)).nearest(to: place)?.meters ?? 0
    }
}
