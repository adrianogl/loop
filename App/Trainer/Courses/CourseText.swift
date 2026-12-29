import Foundation
import Insights
import Metrics
import LoopCore

enum CourseText {
    static let keepCourse = "Manter o percurso"
    static let deleteConfirmation = DSConfirmContent(title: delete + "?", subtitle: deleteMessage, confirmTitle: delete, keepTitle: keepCourse, style: .destructive)

    static let title = "Percursos"
    static let rowTitle = "Percursos"
    static let intro = "O ritmo dos treinos vinculados é ajustado à altimetria. Na prova vale o Pace Pro."
    static let empty = "Nenhum percurso ainda. Crie um ou adicione um curso do Garmin para ajustar o ritmo dos treinos à altimetria."
    static let byTypeGroup = "Por tipo de treino"
    static let byDayGroup = "Por dia da semana"
    static let defaultDetail = "o do tipo de treino"
    static let legendClimb = "subida"
    static let legendFlat = "plano"
    static let legendDescent = "descida"
    static let gainFormat = "+%d m"
    static let nicknameSheetTitle = "Apelido do percurso"
    static let noBinding = "Sem vínculo"
    static let none = "nenhum"
    static let noneOption = "Nenhum"
    static let defaultOption = "Usar o padrão"
    static let raceNote = "Treino de prova fica fora: usa o Pace Pro do relógio."
    static let addFromGarmin = "Adicionar curso do Garmin"
    static let addDayBinding = "Vincular a um dia da semana"
    static let removeDayBinding = "Remover vínculo do dia"
    static let appOnly = "Só no app"
    static let rowValueNone = "nenhum"
    static let othersGroup = "Outros"
    static let closestRule = "O app usa o de tamanho mais perto do treino."
    static let flattestRule = "O app usa o que tem menos subida e descida na parte rápida."
    static let easyRule = "O app usa o de tamanho mais perto do treino. Se houver strides, o que termina mais plano."
    static let hillRule = "O app usa o que tem a subida mais perto da largada."
    static let flattestNote = "o mais plano na parte rápida"
    static let nearestHillNote = "a subida mais perto"
    static let noHill = "Nenhum percurso tem subida de 4% a 6%. Faça numa que você conheça ou na esteira."
    static let courseWithoutHill = "sem subida de 4% a 6%"
    static let courseWithoutAltitude = "sem altitude"
    static let sectionTitle = "Percurso"
    static let change = "Trocar"
    static let chosenForDay = "escolhido para este dia"
    static let mapLabel = "Mapa do percurso com o trajeto colorido por subida, plano e descida"
    static let dayTitleSeparator = " · "
    static let altitudeNote = "O ritmo de cada trecho se ajusta à altimetria do percurso."
    static let finishLabel = "Chegada"

    static func dayTitle(_ day: Day) -> String {
        sectionTitle + dayTitleSeparator + TrainerText.weekdayShort(day) + " \(day.day)"
    }
    static let chooseDayTitle = "Dia da semana"
    static let importTitle = "Cursos do Garmin"
    static let importEmpty = "Todos os cursos do Garmin já estão em Percursos."
    static let importGroup = "No Garmin, fora da lista"
    static let importNoAccount = "Conecte a conta Garmin em Mais › Garmin para importar cursos."
    static let importFailed = "Não deu para carregar os cursos do Garmin."
    static let nicknameLabel = "Apelido"
    static let typeLabel = "Tipo"
    static let originLabel = "Origem"
    static let add = "Adicionar"
    static let retry = "Tentar de novo"
    static let save = "Salvar"
    static let cancel = "Cancelar"
    static let delete = "Excluir percurso"
    static let deleteMessage = "Os vínculos e as trocas que usam este percurso deixam de valer."
    static let garmin = "Garmin"
    static let sameTargets = "mesmos alvos"
    static let separator = " · "

    static func listValue(_ library: CourseLibrary) -> String {
        switch library.courses.count {
        case 0: none
        case 1...2: library.courses.map(\.name).joined(separator: ", ")
        default: "\(library.courses.count)"
        }
    }

    static func kindOption(_ kind: CourseKind) -> String {
        switch kind {
        case .loop: "Volta fechada"
        case .outAndBack: "Ida e volta"
        case .pointToPoint: "Ponto a ponto"
        }
    }

    static func kindNote(_ kind: CourseKind) -> String? {
        switch kind {
        case .loop: nil
        case .outAndBack: "Os pontos são só a ida e o app completa o retorno pelo mesmo caminho. Se a corrida já foi e voltou, escolha Volta fechada."
        case .pointToPoint: "Largada e chegada em lugares diferentes. O app não soma o retorno."
        }
    }

    static func typeName(_ type: CourseWorkoutType) -> String {
        switch type {
        case .long: "Longão"
        case .mediumLong: "Média-longa"
        case .easy: "Rodagem"
        case .hillRun: "Rodagem com subidas"
        case .optionalEasy: "Opcional"
        case .threshold: "Limiar"
        case .vo2max: "VO2 máx"
        case .hills: "Subidas"
        }
    }

    static func kindName(_ kind: CourseKind) -> String {
        switch kind {
        case .loop: "Volta"
        case .outAndBack: "Ida e volta"
        case .pointToPoint: "Ponto a ponto"
        }
    }

    static func typeWithArticle(_ type: CourseWorkoutType) -> String {
        switch type {
        case .long: "o longão"
        case .mediumLong: "a média-longa"
        case .easy: "a rodagem"
        case .hillRun: "a rodagem com subidas"
        case .optionalEasy: "o opcional"
        case .threshold: "o limiar"
        case .vo2max: "o VO2 máx"
        case .hills: "as subidas"
        }
    }

    static func ofType(_ type: CourseWorkoutType) -> String {
        "d" + typeWithArticle(type)
    }

    static func bindingNote(_ type: CourseWorkoutType, weekday: Int? = nil) -> String {
        let day = weekday.map { " de " + weekdayName($0) } ?? ""
        return "Marque os percursos em que você faz \(typeWithArticle(type))\(day). \(pickRule(type))"
    }

    static func pickRule(_ type: CourseWorkoutType) -> String {
        switch type {
        case .long, .mediumLong, .optionalEasy: closestRule
        case .easy: easyRule
        case .threshold, .vo2max: flattestRule
        case .hillRun, .hills: hillRule
        }
    }

    static func inheritedValue(_ type: CourseWorkoutType) -> String {
        "os \(ofType(type))"
    }

    static func hillSummary(_ course: SavedCourse, hill: CourseHill?) -> String {
        let end = hill.map { "subida de \(percent($0.grade)) no km \(shortKilometers($0.footMeters))" }
            ?? (CourseResolver.hasAltitude(course) ? courseWithoutHill : courseWithoutAltitude)
        return sizeSummary(course) + separator + end
    }

    static func percent(_ grade: Double) -> String {
        "\(Int((grade * 100).rounded()))%"
    }

    static func bindingValue(_ courses: [SavedCourse]) -> String {
        switch courses.count {
        case 0: rowValueNone
        case 1: courses[0].name
        default: "\(courses.count) percursos"
        }
    }

    static func boundGroup(_ source: CourseSource) -> String? {
        switch source {
        case .override: nil
        case .day(let binding): capitalized(ofBinding(binding))
        case .type(let type): capitalized(ofType(type))
        }
    }

    static func closestNote(_ meters: Double) -> String {
        let size = shortKilometers(meters)
        return size == "1" ? "o mais perto de 1 km" : "o mais perto dos \(size) km"
    }

    static func sizeSummary(_ course: SavedCourse) -> String {
        kindName(course.kind) + separator + nominal(course)
    }

    private static func capitalized(_ text: String) -> String {
        text.prefix(1).uppercased() + text.dropFirst()
    }

    private static func ofBinding(_ binding: CourseDayBinding) -> String {
        "\(ofType(binding.type)) de \(weekdayName(binding.weekday))"
    }

    static func weekdayName(_ weekday: Int) -> String {
        CourseConstants.weekdayNames[(weekday - 1 + 7) % 7]
    }

    static func dayBindingTitle(_ binding: CourseDayBinding) -> String {
        "\(typeName(binding.type)) de \(weekdayName(binding.weekday))"
    }

    static func dayBindingShort(_ binding: CourseDayBinding) -> String {
        "\(typeName(binding.type)) · \(weekdayName(binding.weekday))"
    }

    static func kilometers(_ meters: Double) -> String {
        String(format: "%.1f km", meters / 1_000).replacingOccurrences(of: ".", with: ",")
    }

    static func shortKilometers(_ meters: Double) -> String {
        let text = String(format: "%.1f", meters / 1_000).replacingOccurrences(of: ".", with: ",")
        return text.hasSuffix(",0") ? String(text.dropLast(2)) : text
    }

    static func nominal(_ course: SavedCourse) -> String {
        shortKilometers(CourseRounding.nominalMeters(CourseResolver.roundMeters(course))) + " km"
    }

    static func measured(_ course: SavedCourse) -> String {
        let measured = shortKilometers(CourseResolver.roundMeters(course)) + " km"
        return measured == nominal(course) ? kindName(course.kind) : "\(kindName(course.kind)) · medido: \(measured)"
    }

    static func summary(_ course: SavedCourse) -> String {
        [kindName(course.kind), nominal(course), CourseResolver.knownGain(course).map { "↑ \(Int($0.rounded())) m" }]
            .compactMap { $0 }.joined(separator: separator)
    }

    static func gain(_ meters: Double) -> String { String(format: gainFormat, Int(meters.rounded())) }

    static func garminSummary(meters: Double?, gain: Double?) -> String {
        [meters.map(kilometers), gain.map { "↑ \(Int($0.rounded())) m" }].compactMap { $0 }.joined(separator: " · ")
    }

    static func source(_ source: CourseSource, options: Int = 1) -> String {
        switch source {
        case .override: chosenForDay
        case .day(let binding): options > 1 ? "1 de \(options) \(ofBinding(binding))" : "padrão \(ofBinding(binding))"
        case .type(let type): options > 1 ? "1 de \(options) \(ofType(type))" : "padrão \(ofType(type))"
        }
    }

    static func altimetry(variation: Double, kind: CourseKind) -> String {
        let stretch = switch kind {
        case .loop: "por volta"
        case .outAndBack: "na ida"
        case .pointToPoint: "da largada à chegada"
        }
        return "Altimetria · \(Int(variation.rounded())) m de variação · \(stretch)"
    }

    static func segment(_ course: TrainerStepCourse, meters: Double) -> String {
        let grade = String(format: "%.1f%%", abs(course.grade) * 100).replacingOccurrences(of: ".", with: ",")
        let label = switch course.kind {
        case .flat: "plano"
        case .climb: "subida \(grade)"
        case .descent: "descida \(grade)"
        }
        return meters > 0 ? "\(kilometers(meters)) · \(label)" : label
    }

    static func heartRate(_ band: TrainerZoneBand?) -> String? {
        guard let low = band?.heartRateLow, let high = band?.heartRateHigh else { return nil }
        return "FC \(low)–\(high)"
    }

    static func legName(_ index: Int, in route: CourseRoute) -> String {
        let role = route.legs[index].role
        let total = route.legs.filter { $0.role == role }.count
        let number = route.legs[...index].filter { $0.role == role }.count
        guard total > 1 else { return roleName(role) }
        return "\(roleName(role)) \(number) de \(total)"
    }

    static func legHeader(_ name: String, steps: Int?) -> String {
        guard let steps else { return "\(name) · \(sameTargets)" }
        return "\(name) · \(steps) \(steps == 1 ? "passo" : "passos")"
    }

    static func roleName(_ role: CourseLegRole) -> String {
        switch role {
        case .lap: "Volta"
        case .out: "Ida"
        case .back: "Retorno"
        }
    }

    static func dayPickerRow(_ weekday: Int, type: CourseWorkoutType) -> String {
        "\(typeName(type)) de \(weekdayName(weekday))"
    }
}
