import Foundation

enum RecoveryText {
    private typealias C = RecoveryConstants

    static func dayHour(_ date: Date, calendar: Calendar = .current) -> String {
        let weekday = date.formatted(.dateTime.weekday(.abbreviated).locale(WorkoutConstants.locale))
        let hour = calendar.component(.hour, from: date)
        let minute = calendar.component(.minute, from: date)
        let time = minute == 0 ? String(format: C.hourFormat, hour) : String(format: C.hourMinuteFormat, hour, minute)
        return String(format: C.readyAtFormat, weekday, time)
    }

    static func name(_ next: RecoveryNext) -> String {
        guard let km = next.kilometers, !next.title.lowercased().contains("km") else { return next.title }
        return String(format: C.nextKilometersFormat, next.title, TodayText.decimal(km, fractionDigits: km.rounded() == km ? 0 : 1))
    }

    static func heroLabel(_ estimate: RecoveryEstimate, calendar: Calendar = .current) -> String {
        let article = estimate.kind.flatMap { C.kindArticle[$0] } ?? C.fallbackArticle
        let noun = estimate.kind.flatMap { C.kindNoun[$0] } ?? C.fallbackNoun
        return String(format: C.heroLabelFormat, article, noun, dayName(estimate.end, now: estimate.now, calendar: calendar))
    }

    static func heroState(_ estimate: RecoveryEstimate, calendar: Calendar = .current) -> String {
        estimate.remainingHours <= 0 ? C.heroComplete : String(format: C.heroPendingFormat, dayHour(estimate.readyAt, calendar: calendar))
    }

    private static func dayName(_ date: Date, now: Date, calendar: Calendar) -> String {
        if calendar.isDate(date, inSameDayAs: now) { return C.todayWord }
        if let yesterday = calendar.date(byAdding: .day, value: -1, to: now), calendar.isDate(date, inSameDayAs: yesterday) { return C.yesterdayWord }
        let names = WeeklyReportConstants.weekdayNames
        return names[(calendar.component(.weekday, from: date) - 1) % names.count]
    }
}
