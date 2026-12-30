import WorkoutAnalysis

struct ScoreTableRow: Identifiable, Equatable {
    let id: Int
    let name: String
    let values: [String]
    var isOnTarget: Bool?
    var isCurrent = false
}

struct ScoreTable: Equatable {
    let columns: [String]
    let rows: [ScoreTableRow]
    var note: String?
}

struct ScoreScaleEnd: Equatable {
    let value: String
    let caption: String
}

struct ScoreScale: Equatable {
    let position: Double
    let ends: [ScoreScaleEnd]
}

struct ScorePartDetail: Equatable {
    var sentence: String?
    var scale: ScoreScale?
    var table: ScoreTable?
}

struct ScoreLead: Equatable {
    let title: String
    let text: String?
}

struct ScoreCardData: Equatable {
    let lead: ScoreLead
    let rows: [ScoreRowData]
    let details: [ScorePart: ScorePartDetail]
    let sum: String
    let value: Int
}

struct ScoreFactRow {
    let positions: [Int]
    let isOnTarget: Bool
}
