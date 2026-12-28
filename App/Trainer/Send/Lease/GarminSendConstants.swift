import Foundation
import OSLog

enum GarminSendConstants {
    static let path = "api/v1/send-lease"
    static let leaseName = "garmin"
    static let nameQuery = "name"
    static let holderQuery = "holder"
    static let holderKey = "sendLeaseHolder"
    static let ttlSeconds = 120
    static let renewAfter: TimeInterval = 40
    static let busyRetries = 3
    static let busyRetryDelay: Duration = .seconds(3)
    static let cleaningReserve: TimeInterval = 10
    static let okStatus = 200
    static let missingStatus = 404
    static let recentSendGrace: TimeInterval = 5 * 60
    static let logger = Logger(subsystem: "loop", category: "GarminSend")
}
