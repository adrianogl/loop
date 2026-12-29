import Foundation

extension CourseRoute {
    public var turns: [Double] {
        zip(legs, legs.dropFirst()).filter { $0.0.role == .out }.map(\.0.endMeters)
    }

    public var reach: Double {
        legs.map { max($0.from, $0.to) }.max() ?? 0
    }

    public func positions(of courseMeters: Double) -> [Double] {
        let passes = sameSpots(as: courseMeters).flatMap { meters in
            legs.compactMap { leg -> Double? in
                let reached = min(max(meters, min(leg.from, leg.to)), max(leg.from, leg.to))
                guard abs(meters - reached) <= CourseRouteConstants.markToleranceMeters else { return nil }
                return leg.startMeters + abs(reached - leg.from)
            }
        }
        return passes.sorted().reduce(into: []) { positions, position in
            if let last = positions.last, position - last < CourseRouteConstants.markSpacingMeters { return }
            positions.append(position)
        }
    }

    private func sameSpots(as courseMeters: Double) -> [Double] {
        guard let lap = legs.last(where: { $0.role == .lap }) else { return [courseMeters] }
        let lapMeters = legs.last?.role == .lap ? lap.to + finishGap : lap.to
        let isAtTheStart = [0, lapMeters].contains { abs(courseMeters - $0) < CourseRouteConstants.markSpacingMeters }
        return isAtTheStart ? [courseMeters, 0, lapMeters] : [courseMeters]
    }

    public static func plan(kind: CourseKind, courseMeters: Double, workoutMeters: Double) -> CourseRoute {
        guard courseMeters.isFinite, workoutMeters.isFinite, courseMeters > 0, workoutMeters > 0 else {
            return CourseRoute(legs: [], finishGap: 0)
        }
        if kind == .pointToPoint { return pointToPoint(courseMeters: courseMeters, workoutMeters: workoutMeters) }
        let roles: [CourseLegRole] = kind == .loop ? [.lap] : [.out, .back]
        let roundMeters = courseMeters * Double(roles.count)
        let rounds = ((workoutMeters + CourseRouteConstants.toleranceMeters) / roundMeters).rounded(.down)
        guard rounds <= CourseRouteConstants.maximumRounds else {
            return CourseRoute(legs: [], finishGap: 0)
        }
        let leftover = workoutMeters - rounds * roundMeters

        var builder = CourseRouteBuilder()
        for _ in 0..<Int(rounds) {
            for role in roles {
                builder.add(role, courseMeters)
            }
        }
        guard leftover >= CourseRouteConstants.toleranceMeters else {
            return CourseRoute(legs: builder.legs, finishGap: 0)
        }
        if rounds > 0, leftover <= CourseRouteConstants.overrunMeters {
            builder.extendLast(by: leftover)
            return CourseRoute(legs: builder.legs, finishGap: 0)
        }
        let finishGap = courseMeters - leftover
        if kind == .loop, finishGap <= CourseRouteConstants.nearLapMeters {
            builder.add(.lap, leftover)
            return CourseRoute(legs: builder.legs, finishGap: finishGap)
        }
        builder.add(.out, leftover / 2)
        builder.add(.back, leftover / 2)
        return CourseRoute(legs: builder.legs, finishGap: 0)
    }
}

extension CourseRoute {
    private static func pointToPoint(courseMeters: Double, workoutMeters: Double) -> CourseRoute {
        let passes = ((workoutMeters + CourseRouteConstants.toleranceMeters) / courseMeters).rounded(.down)
        guard passes <= CourseRouteConstants.maximumRounds * 2 else { return CourseRoute(legs: [], finishGap: 0) }
        let leftover = workoutMeters - passes * courseMeters

        var builder = CourseRouteBuilder()
        for pass in 0..<Int(passes) {
            builder.add(pass.isMultiple(of: 2) ? .out : .back, courseMeters)
        }
        guard leftover >= CourseRouteConstants.toleranceMeters else {
            return CourseRoute(legs: builder.legs, finishGap: 0)
        }
        if passes > 0, leftover <= CourseRouteConstants.overrunMeters {
            builder.extendLast(by: leftover)
            return CourseRoute(legs: builder.legs, finishGap: 0)
        }
        if Int(passes).isMultiple(of: 2) {
            builder.add(.out, leftover)
        } else {
            builder.add(.back, from: courseMeters, to: courseMeters - leftover)
        }
        return CourseRoute(legs: builder.legs, finishGap: passes == 0 ? courseMeters - leftover : 0)
    }
}

extension CourseRoute {
    public static func toHill(kind: CourseKind, courseMeters: Double, approachMeters: Double, footMeters: Double) -> CourseRoute? {
        let tolerance = CourseRouteConstants.toleranceMeters
        guard courseMeters.isFinite, approachMeters.isFinite, footMeters.isFinite, courseMeters > 0, approachMeters >= 0,
              footMeters >= -tolerance, footMeters <= courseMeters + tolerance else { return nil }
        let foot = min(max(footMeters, 0), courseMeters)
        let roles: [CourseLegRole] = kind == .loop ? [.lap] : [.out, .back]
        let roundMeters = courseMeters * Double(roles.count)
        let longestLeftover = 2 * courseMeters - foot
        let rounds = max(((approachMeters - longestLeftover - tolerance) / roundMeters).rounded(.up), 0)
        let leftover = approachMeters - rounds * roundMeters
        guard rounds <= CourseRouteConstants.maximumRounds, leftover >= foot - tolerance else { return nil }

        var builder = CourseRouteBuilder()
        for _ in 0..<Int(rounds) {
            for role in roles {
                builder.add(role, courseMeters)
            }
        }
        let turn = min((leftover + foot) / 2, courseMeters)
        if turn - foot < tolerance {
            if leftover >= tolerance { builder.add(.out, leftover) }
        } else {
            builder.add(.out, turn)
            builder.add(.back, from: turn, to: foot)
        }
        return CourseRoute(legs: builder.legs, finishGap: foot)
    }
}

private struct CourseRouteBuilder {
    private(set) var legs: [CourseLeg] = []

    mutating func add(_ role: CourseLegRole, _ meters: Double) {
        add(role, from: role == .back ? meters : 0, to: role == .back ? 0 : meters)
    }

    mutating func add(_ role: CourseLegRole, from: Double, to: Double) {
        legs.append(CourseLeg(role: role, from: from, to: to, startMeters: legs.last?.endMeters ?? 0, meters: abs(to - from)))
    }

    mutating func extendLast(by meters: Double) {
        guard let last = legs.popLast() else { return }
        legs.append(CourseLeg(
            role: last.role, from: last.from, to: last.to, startMeters: last.startMeters, meters: last.meters + meters
        ))
    }
}

extension CourseRounding {
    public static func nominalMeters(_ measured: Double) -> Double {
        let step = CourseRouteConstants.roundingMeters
        let slack = CourseRouteConstants.roundingSlack
        guard measured.isFinite, measured >= step - slack else { return measured }
        return ((measured + slack) / step).rounded(.down) * step
    }
}
