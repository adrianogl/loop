import OSLog

enum SleepArrivalConstants {
    static let logger = Logger(subsystem: "loop", category: "SleepArrival")
    static let backgroundTaskName = "sleep-arrival"
    static let permissionRequestedKey = "sleepArrivalPermissionRequested"
}
