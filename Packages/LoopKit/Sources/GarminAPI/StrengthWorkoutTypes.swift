import Foundation

public struct StrengthExercise: Sendable, Equatable, Codable {
    public var name: String
    public var detail: String?
    public var category: String?
    public var exerciseKey: String?
    public var reps: Int?
    public var seconds: Double?
    public var weight: Double?

    public init(name: String, detail: String?, category: String?, exerciseKey: String?, reps: Int?, seconds: Double?, weight: Double? = nil) {
        self.name = name
        self.detail = detail
        self.category = category
        self.exerciseKey = exerciseKey
        self.reps = reps
        self.seconds = seconds
        self.weight = weight
    }
}

public struct StrengthBlock: Sendable, Equatable, Codable {
    public var exercises: [StrengthExercise]
    public var sets: Int
    public var restSeconds: Double?
    public var note: String?

    public init(exercises: [StrengthExercise], sets: Int, restSeconds: Double?, note: String? = nil) {
        self.exercises = exercises
        self.sets = sets
        self.restSeconds = restSeconds
        self.note = note
    }
}

public struct StrengthWorkout: Sendable, Equatable, Codable, Identifiable {
    public var id: Int64
    public var day: String
    public var title: String
    public var blocks: [StrengthBlock]

    public init(id: Int64, day: String, title: String, blocks: [StrengthBlock]) {
        self.id = id
        self.day = day
        self.title = title
        self.blocks = blocks
    }

    public var totalSets: Int {
        blocks.reduce(0) { $0 + $1.sets * $1.exercises.count }
    }
}

public struct StrengthSet: Sendable, Equatable, Codable {
    public var category: String?
    public var exerciseKey: String?
    public var reps: Int?
    public var weight: Double?
    public var seconds: Double?

    public init(category: String?, exerciseKey: String?, reps: Int?, weight: Double?, seconds: Double? = nil) {
        self.category = category
        self.exerciseKey = exerciseKey
        self.reps = reps
        self.weight = weight
        self.seconds = seconds
    }
}

struct ExerciseSetsDTO: Decodable {
    struct Exercise: Decodable {
        let category: String?
        let name: String?
    }

    struct Set: Decodable {
        let exercises: [Exercise]?
        let repetitionCount: Int?
        let weight: Double?
        let duration: Double?
        let setType: String?
        let startTime: String?
    }

    let exerciseSets: [Set]?
}
