public enum StrengthSetFit: String, Sendable, Equatable {
    case asPlanned, above, below
}

public struct StrengthMuscleEntry: Sendable, Equatable {
    public var category: String?
    public var catalogId: String?
    public var sets: Int

    public init(category: String?, catalogId: String? = nil, sets: Int) {
        self.category = category
        self.catalogId = catalogId
        self.sets = sets
    }
}

public struct StrengthMuscleTotal: Sendable, Equatable, Identifiable {
    public var id: MuscleGroup { group }
    public var group: MuscleGroup
    public var sets: Double
}

public struct StrengthMuscleOverview: Sendable, Equatable {
    public var totals: [StrengthMuscleTotal]
    public var levels: [MuscleGroup: Int]
    public var sets: Int
    public var legSets: Int
    public var unmappedSets: Int
}

public struct StrengthSetAssignment: Sendable, Equatable {
    public var done: [String: [LiveStrengthSetResult]]
    public var unmatched: Int
}

struct StrengthSetSlot {
    let exercise: LiveStrengthExercise
    let categories: Set<String>
}
