import Metrics
import TrainingCore

struct PredictionTableKey: Hashable, Sendable {
    let distances: [Double]
    let efforts: [Effort]
    let days: [Day]
}
