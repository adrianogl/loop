struct TrainerReasonClosing: Equatable {
    let block: TrainerQualityBlock
    let restSeconds: Double?
    let fasterSeconds: Double?
}

public struct TrainerReason: Sendable, Equatable {
    public let purpose: String
    public let format: String
    public let pace: String

    public init(purpose: String, format: String, pace: String) {
        self.purpose = purpose
        self.format = format
        self.pace = pace
    }
}
