enum AppUpdateText {
    static func title(_ update: AppUpdate) -> String {
        "Versão \(update.latest) disponível"
    }

    static func body(_ update: AppUpdate) -> String {
        guard let first = update.highlights.first else {
            return "Este aparelho está na \(update.installed). Instale pelo Mac para receber as novidades."
        }
        return "Este aparelho está na \(update.installed). Instale pelo Mac para ter: \(first.title)."
    }

    static func noticeText(_ update: AppUpdate) -> String {
        update.highlights.isEmpty
            ? body(update)
            : "Este aparelho está na \(update.installed). Instale pelo Mac para ter:"
    }

    static func open(_ section: AppSection) -> String {
        "Abrir \(section.title)"
    }

    static func link(_ section: AppSection) -> String {
        "\(section.title) ›"
    }

    static let openSettings = "Ver em Mais › Sobre"
    static let dismiss = "Agora não"
}
