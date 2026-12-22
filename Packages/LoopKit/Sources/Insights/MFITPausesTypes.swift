import LoopCore

public struct MFITPause: Codable, Sendable, Equatable {
    public let start: Day
    public let end: Day?

    public init(start: Day, end: Day?) {
        self.start = start
        self.end = end
    }
}

public struct MFITPauses: Codable, Sendable, Equatable {
    public static let none = MFITPauses(items: [])

    public let items: [MFITPause]

    public init(items: [MFITPause]) {
        self.items = items
    }
}
