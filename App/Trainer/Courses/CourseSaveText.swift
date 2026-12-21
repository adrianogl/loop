import Foundation

enum CourseSaveText {
    static let link = "Salvar como percurso"
    static let title = "Novo percurso"
    static let lapOption = "Volta completa"
    static let wholeOption = "Atividade inteira"
    static let nameLabel = "Nome"
    static let namePlaceholder = "Ex.: Parque"
    static let kindLabel = "Tipo"
    static let bindingLabel = "Vincular a"
    static let saveButton = "Salvar no Garmin"
    static let saveHint = "Vira um curso no Garmin Connect e entra na sua lista de percursos."
    static let saving = "Salvando…"
    static let attentionMark = "! "
    static let appOnlyButton = "Salvar só no app"
    static let savedTitle = "Depois de salvo"
    static let failedTitle = "Não deu para criar o curso no Garmin"
    static let exportButton = "Exportar GPX"
    static let exportHint = "Abre o menu de compartilhar: salve em Arquivos ou mande para o computador. No Garmin Connect: Treinos › Cursos › Importar."
    static let mapLabel = "Mapa do trecho escolhido"

    static func spanTitle(_ title: String, meters: Double) -> String {
        "\(title) · \(CourseText.kilometers(meters))"
    }

    static func alreadySaved(_ name: String) -> String {
        "Já está na lista como \(name)."
    }

    static func subtitle(title: String, date: String, meters: Double) -> String {
        "\(title), \(date) · \(CourseText.kilometers(meters))"
    }

    static func lapsNote(_ count: Int, hasApproach: Bool) -> String {
        let found = count == 2 ? "Achamos 2 voltas iguais." : "Achamos \(count) voltas iguais."
        return hasApproach ? found + " O trajeto até a primeira volta (pontilhado) fica de fora." : found
    }

    static func failedText(_ name: String) -> String {
        "O \(name) já está na sua lista e ajusta o ritmo dos treinos. Para ter o curso no relógio, exporte o GPX e importe no Garmin Connect."
    }

    static func appOnlyNote(_ name: String) -> String {
        "Na lista de percursos, o \(name) fica marcado “só no app” até aparecer um curso com o mesmo trajeto no Garmin."
    }
}
