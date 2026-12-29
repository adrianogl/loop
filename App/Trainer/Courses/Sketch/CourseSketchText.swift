import Foundation
import Metrics

enum CourseSketchText {
    static let group = "Rascunhos"
    static let savedGroup = "Salvos"
    static let title = "Rascunho"
    static let save = "Salvar rascunho"
    static let saveFailed = "Não deu para salvar o rascunho. Tente de novo."
    static let delete = "Apagar rascunho"
    static let menu = "Opções do rascunho"
    static let deleteConfirmation = DSConfirmContent(
        title: "Apagar o rascunho?", subtitle: "O desenho some de todos os seus aparelhos.", confirmTitle: delete, keepTitle: "Manter o rascunho", style: .destructive
    )
    static let leaveNew = DSConfirmContent(
        title: "Sair do desenho?", subtitle: "O percurso ainda não foi salvo.", confirmTitle: "Descartar", keepTitle: "Continuar desenhando", saveTitle: save, style: .destructive
    )
    static let leaveSketch = DSConfirmContent(
        title: "Sair do desenho?", subtitle: "As mudanças ainda não foram salvas no rascunho.", confirmTitle: "Descartar mudanças", keepTitle: "Continuar desenhando",
        saveTitle: save, style: .destructive
    )

    private static let locale = Locale(identifier: "pt_BR")

    static func name(_ sketch: CourseSketch) -> String {
        let name = sketch.name.trimmingCharacters(in: .whitespacesAndNewlines)
        return name.isEmpty ? title : name
    }

    static func detail(_ sketch: CourseSketch, now: Date = .now, calendar: Calendar = .current) -> String {
        let distance = sketch.meters.flatMap { $0 > 0 ? CourseEditorText.distance(CourseRounding.nominalMeters($0)) + " km" : nil }
        return [CourseText.kindName(sketch.kind), distance, savedAt(sketch.updatedAt, now: now, calendar: calendar)]
            .compactMap { $0 }.joined(separator: CourseText.separator)
    }

    static func savedAt(_ date: Date, now: Date, calendar: Calendar) -> String {
        var style = Date.FormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone)
        let time = date.formatted(style.hour(.twoDigits(amPM: .omitted)).minute(.twoDigits))
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: date), to: calendar.startOfDay(for: now)).day
        if days == 0 { return "hoje, \(time)" }
        if days == 1 { return "ontem, \(time)" }
        style = style.day().month(.abbreviated)
        return "\(date.formatted(style)), \(time)"
    }
}
