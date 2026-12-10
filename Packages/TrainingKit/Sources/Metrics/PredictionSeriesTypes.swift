import TrainingCore

struct PredictionCandidate {
    let effort: Effort
    let index: Int
    let predicted: Double
    let window: Double
}

struct PredictionKindWindow {
    let candidates: [PredictionCandidate]
    var next = 0
    var oldest = 0
    var queue: [PredictionCandidate] = []
    var head = 0

    init(candidates: [PredictionCandidate]) {
        self.candidates = candidates
    }
}
