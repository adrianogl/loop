import Metrics
import LoopCore

struct PredictionTableKey: Hashable, Sendable {
    let distances: [Double]
    let efforts: [Effort]
    let days: [Day]
}
