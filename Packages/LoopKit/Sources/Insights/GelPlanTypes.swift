import Foundation
import LoopCore

public struct GelFade: Sendable, Equatable {
    public let day: Day
    public let km: Int

    public init(day: Day, km: Int) {
        self.day = day
        self.km = km
    }
}

public struct GelRouteBlock: Sendable, Equatable {
    public let startMeters: Double
    public let endMeters: Double

    public init(startMeters: Double, endMeters: Double) {
        self.startMeters = startMeters
        self.endMeters = endMeters
    }
}

public struct GelPlanInput: Sendable, Equatable {
    public var meters: Double
    public var seconds: Double
    public var stopMeters: [Double]
    public var blocks: [GelRouteBlock]
    public var isLong: Bool
    public var fade: GelFade?

    public init(meters: Double, seconds: Double, stopMeters: [Double] = [], blocks: [GelRouteBlock] = [], isLong: Bool, fade: GelFade? = nil) {
        self.meters = meters
        self.seconds = seconds
        self.stopMeters = stopMeters
        self.blocks = blocks
        self.isLong = isLong
        self.fade = fade
    }
}

public struct Gel: Sendable, Equatable, Identifiable {
    public let number: Int
    public let km: Double
    public let minutes: Int
    public let inPause: Bool
    public let movedByFade: Bool

    public var id: Int { number }

    public init(number: Int, km: Double, minutes: Int, inPause: Bool, movedByFade: Bool) {
        self.number = number
        self.km = km
        self.minutes = minutes
        self.inPause = inPause
        self.movedByFade = movedByFade
    }
}

public struct GelPlan: Sendable, Equatable {
    public let gels: [Gel]
    public let totalMeters: Double
    public let blocks: [GelRouteBlock]
    public let fade: GelFade?

    public init(gels: [Gel], totalMeters: Double, blocks: [GelRouteBlock], fade: GelFade?) {
        self.gels = gels
        self.totalMeters = totalMeters
        self.blocks = blocks
        self.fade = fade
    }

    public var hasPauses: Bool { !blocks.isEmpty }
    public var movedGel: Gel? { gels.first(where: \.movedByFade) }
}
