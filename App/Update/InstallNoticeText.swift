import Foundation

enum InstallNoticeText {
    static func title(_ event: InstallEvent) -> String {
        switch event {
        case .updated(let version, let highlights):
            highlights.count == 1 ? "loop \(version): \(highlights[0].title)" : "loop \(version) instalado"
        case .renewed: "Instalação renovada"
        }
    }

    static func body(_ event: InstallEvent, calendar: Calendar) -> String {
        switch event {
        case .updated(_, let highlights):
            if highlights.isEmpty { return "Toque para ver a versão em Mais › Sobre." }
            if highlights.count == 1 { return [highlights[0].detail.map(sentence), "Toque para ver."].compactMap { $0 }.joined(separator: " ") }
            return "Novidades: " + highlights.map(\.title).map(sentence).joined(separator: " ")
        case .renewed(let expiry):
            return "O app vale até \(InstallExpiryText.day(expiry, calendar: calendar)) às \(hour(expiry, calendar: calendar)). Nada a fazer."
        }
    }

    static func cardTitle(_ card: InstalledCard) -> String {
        "Novo na \(card.version)"
    }

    static let installedToday = "instalada hoje"
    static let collapsedFallback = "Novidades desta versão"
    static let expandedValue = "aberto"
    static let collapsedValue = "fechado"

    static func collapsedLine(_ card: InstalledCard) -> String {
        guard let first = card.highlights.first else { return collapsedFallback }
        let more = card.highlights.count > 1 ? " e mais \(card.highlights.count - 1)" : ""
        return "Novidades: \(first.title.prefix(1).lowercased() + first.title.dropFirst())\(more)"
    }

    static func collapsedLabel(_ card: InstalledCard) -> String {
        "Versão \(card.version) instalada. \(collapsedLine(card))"
    }
    static let noHighlights = "Correções e ajustes internos. Detalhes em Mais › Sobre."

    static let dismiss = "Entendi"

    private static func sentence(_ note: String) -> String {
        note.hasSuffix(".") ? note : note + "."
    }

    private static func hour(_ date: Date, calendar: Calendar) -> String {
        let parts = calendar.dateComponents([.hour, .minute], from: date)
        return parts.minute == 0 ? "\(parts.hour ?? 0)h" : String(format: "%dh%02d", parts.hour ?? 0, parts.minute ?? 0)
    }
}
