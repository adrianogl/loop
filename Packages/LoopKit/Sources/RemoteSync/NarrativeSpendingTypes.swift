public struct NarrativeMonth: Codable, Equatable, Sendable {
    public var month: String
    public var spentUsd: Double
    public var texts: Int

    public init(month: String, spentUsd: Double, texts: Int) {
        self.month = month
        self.spentUsd = spentUsd
        self.texts = texts
    }
}

public struct NarrativeCredit: Codable, Equatable, Sendable {
    public var totalUsd: Double
    public var remainingUsd: Double
    public var expiresOn: String

    public init(totalUsd: Double, remainingUsd: Double, expiresOn: String) {
        self.totalUsd = totalUsd
        self.remainingUsd = remainingUsd
        self.expiresOn = expiresOn
    }
}

public struct NarrativeSpending: Codable, Equatable, Sendable {
    public var month: String
    public var spentUsd: Double
    public var limitUsd: Double
    public var texts: Int
    public var textLimit: Int
    public var averageUsd: Double
    public var failed: Int
    public var estimated: Int
    public var history: [NarrativeMonth]
    public var credit: NarrativeCredit?

    public init(
        month: String, spentUsd: Double, limitUsd: Double, texts: Int, textLimit: Int, averageUsd: Double, failed: Int = 0, estimated: Int = 0,
        history: [NarrativeMonth] = [], credit: NarrativeCredit? = nil
    ) {
        self.month = month
        self.spentUsd = spentUsd
        self.limitUsd = limitUsd
        self.texts = texts
        self.textLimit = textLimit
        self.averageUsd = averageUsd
        self.failed = failed
        self.estimated = estimated
        self.history = history
        self.credit = credit
    }
}
