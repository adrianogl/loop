import Foundation

enum GarminRacePredictionsConstants {
    static let socialProfilePath = "/userprofile-service/socialProfile"
    static let dailyPathPrefix = "/metrics-service/metrics/racepredictions/daily/"
    static let fromQuery = "fromCalendarDate"
    static let toQuery = "toCalendarDate"
    static let displayNameTTL: TimeInterval = 86_400
    static let maxDaysPerRequest = 366
}
