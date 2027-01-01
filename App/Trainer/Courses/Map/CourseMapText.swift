import Foundation
import Insights
import Metrics

enum CourseMapText {
    static let whole = "Inteiro"
    static let expand = "Expandir mapa"
    static let expandHint = "Abre o mapa em tela cheia"
    static let close = "Fechar mapa"
    static let stageHint = "Aproxima o mapa neste trecho"
    static let altitude = "Altimetria"
    static let pauseFormat = "depois, %@ parado"

    static func title(_ resolved: ResolvedCourse, workout: TrainerWorkout) -> String {
        resolved.course.name + CourseText.separator + TrainerText.distance(workout.totalMeters)
    }

    static func leg(_ leg: CourseMapLeg) -> String {
        switch leg {
        case .whole: whole
        case .out: CourseText.roleName(.out)
        case .back: CourseText.roleName(.back)
        }
    }

    static func terrain(_ kind: CourseSegmentKind) -> String {
        switch kind {
        case .flat: "Plano"
        case .climb: "Subida"
        case .descent: "Descida"
        }
    }

    static func terrain(_ kind: CourseSegmentKind, grade: Double) -> String {
        kind == .flat ? terrain(kind) : "\(terrain(kind)) de \(percent(grade))"
    }

    static func percent(_ grade: Double) -> String {
        decimal(abs(grade) * 100) + "%"
    }

    static func gain(_ course: TrainerStepCourse, meters: Double) -> String? {
        let gain = Int((course.grade * meters).rounded())
        switch course.kind {
        case .climb where gain > 0: return "+\(gain) m"
        case .descent where gain < 0: return "−\(-gain) m"
        default: return nil
        }
    }

    static func stretch(_ range: ClosedRange<Double>) -> String {
        "km \(kilometer(range.lowerBound)) a \(kilometer(range.upperBound))"
    }

    static func position(_ meters: Double) -> String {
        "km " + kilometer(meters)
    }

    static func altitude(_ meters: Double) -> String {
        "\(Int(meters.rounded())) m"
    }

    static func tick(_ meters: Double, isLast: Bool) -> String {
        let text = CourseText.shortKilometers(meters)
        return isLast ? text + " km" : text
    }

    static func spoken(_ reading: CourseMapReading) -> String {
        [position(reading.meters), reading.segment.map { terrain($0.kind, grade: $0.grade) }, altitude(reading.altitude)]
            .compactMap { $0 }.joined(separator: ", ")
    }

    private static func kilometer(_ meters: Double) -> String {
        decimal(meters / 1_000)
    }

    private static func decimal(_ value: Double) -> String {
        String(format: "%.1f", value).replacingOccurrences(of: ".", with: ",")
    }
}
