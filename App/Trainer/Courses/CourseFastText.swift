import Foundation

enum CourseFastText {
    static let title = "Parte rápida"
    static let flat = "plana"
    static let warmup = "aquecimento"
    static let fast = "parte rápida"
    static let strides = "strides"

    static func value(_ part: CourseFastPart) -> String {
        part.isFlat ? flat : "\(distance(part.unevenMeters)) em subida ou descida"
    }

    static func spoken(_ part: CourseFastPart) -> String {
        "\(title): \(value(part))."
    }

    static func label(_ part: CourseFastPart) -> String {
        part.isStrides ? strides : fast
    }

    private static func distance(_ meters: Double) -> String {
        let rounded = CourseRouteText.tens(meters)
        return rounded < CourseRouteTextConstants.shortLeftoverMeters ? "\(rounded) m" : "\(CourseText.shortKilometers(meters)) km"
    }
}
