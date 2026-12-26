import CryptoKit
import Foundation

enum DetailedNarrativeKey {
    static func make(_ activityId: Int64) -> String {
        SHA256.hash(data: Data("\(DetailedNarrativeConstants.keyPrefix)\(activityId)".utf8)).map { String(format: "%02x", $0) }.joined()
    }
}
