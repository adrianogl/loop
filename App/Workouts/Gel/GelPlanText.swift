import Foundation
import Insights

enum GelPlanText {
    private typealias C = GelPlanTextConstants

    static func kilometer(_ km: Double) -> String {
        TodayText.decimal(km, fractionDigits: km == km.rounded() ? 0 : 1)
    }

    static func todayTitle(_ plan: GelPlan) -> String {
        plan.gels.count == 1 ? C.singular : String(format: C.pluralFormat, plan.gels.count)
    }

    static func kilometers(_ plan: GelPlan) -> String {
        plan.gels.map { String(format: C.kilometerFormat, kilometer($0.km)) }.joined(separator: C.separator)
    }

    static func fact(_ plan: GelPlan) -> String {
        String(format: C.factFormat, plan.gels.map { String(format: C.kilometerFormat, kilometer($0.km)) }.joined(separator: C.factSeparator), plan.gramsPerGel)
    }

    static func todayNote(_ plan: GelPlan) -> String {
        plan.gels.contains(where: \.inPause) ? C.pauseNote : C.waterNote
    }

    static func sectionTitle(_ plan: GelPlan) -> String {
        String(format: C.sectionFormat, plan.gels.count)
    }

    static func laneTitle(_ gel: Gel) -> String {
        String(format: gel.inPause ? C.pauseFormat : C.laneKilometerFormat, kilometer(gel.km))
    }

    static func minutes(_ gel: Gel) -> String {
        String(format: C.minutesFormat, gel.minutes)
    }

    static func rule(_ plan: GelPlan) -> String {
        let base = String(format: plan.spacing.isSpread ? C.spreadFormat : C.everyFormat, plan.spacing.minutes)
        return base + (plan.hasPauses ? C.pauseRule : "") + C.lastWindowRule
    }

    static func total(_ plan: GelPlan) -> String {
        String(format: C.totalFormat, plan.totalGrams, Int(plan.gramsPerHour.rounded()))
    }

    static func grams(_ grams: Int) -> String {
        String(format: C.gramsFormat, grams)
    }

    static func fadeNote(_ plan: GelPlan) -> String? {
        guard let fade = plan.fade, let gel = plan.movedGel else { return nil }
        let date = String(format: C.dateFormat, fade.day.day, fade.day.month)
        let lead = max(0, Int((Double(fade.km) - gel.km).rounded()))
        return String(format: C.fadeFormat, date, fade.km, subject(gel, count: plan.gels.count), lead)
    }

    static func endLabel(_ plan: GelPlan) -> String {
        kilometer(plan.totalMeters / WorkoutConstants.metersPerKilometer)
    }

    static func startLabel() -> String { C.start }

    static func circleLabel(_ gel: Gel) -> String { "\(gel.number)" }

    static func countLabel(_ plan: GelPlan) -> String { "\(plan.gels.count)" }

    static func laneAccessibility(_ gel: Gel) -> String {
        String(format: C.accessibilityFormat, laneTitle(gel), minutes(gel))
    }

    private static func subject(_ gel: Gel, count: Int) -> String {
        if count == 1 { return C.onlyGel }
        return C.ordinals.indices.contains(gel.number - 1) ? C.ordinals[gel.number - 1] : String(format: C.numberedFormat, gel.number)
    }
}
