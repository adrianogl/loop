import Foundation

enum HistoryBadgesText {
    static let name = "Histórico"
    static let firstLongs: [Double: String] = [
        15_000: "Primeira de 15 km", 21_097.5: "Primeira meia", 30_000: "Primeira de 30 km", 42_195: "Primeira maratona",
    ]

    static func kilometers(_ value: Int) -> String { "\(number(value)) km" }
    static func runs(_ value: Int) -> String { "\(number(value)) corridas" }
    static func longs(_ value: Int) -> String { "\(value) corridas de 20 km" }
    static func ascent(_ value: Int) -> String { "\(number(value)) m" }
    static func strength(_ value: Int) -> String { "\(value) treinos" }
    static func weeks(_ value: Int) -> String { "\(value) semanas correndo" }

    private static func number(_ value: Int) -> String {
        value.formatted(.number.locale(Locale(identifier: "pt_BR")))
    }
}
