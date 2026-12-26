import Foundation

public enum TrainerLongFinish: String, Codable, Sendable, CaseIterable {
    case progressive
    case fastFinish
    case marathonBlocks
}

public struct TrainerStrongLong: Sendable, Equatable {
    public var finish: TrainerLongFinish
    public var repeats: Int
    public var meters: Double

    public init(finish: TrainerLongFinish, repeats: Int = 1, meters: Double) {
        self.finish = finish
        self.repeats = repeats
        self.meters = meters
    }

    public var strongMeters: Double { Double(repeats) * meters }
}
