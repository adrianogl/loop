import CoreGraphics
import Metrics

enum ReadinessFactorColumnsConstants {
    static let names: [ReadinessComponent: String] = [.hrv: "HRV", .sleep: "Sono", .load: "Carga", .bodyBattery: "Body Battery"]
    static let weights: [ReadinessComponent: Double] = [.bodyBattery: 1.3]
    static let missing = "–"
    static let valueSize: CGFloat = 22
    static let valueHeight: CGFloat = 26
    static let arrowSize: CGFloat = 13
    static let labelSpacing: CGFloat = 1
}
