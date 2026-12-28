import CryptoKit
import Foundation
import Insights
import LoopCore

enum PlanChangeEventId {
    private struct Created: Encodable {
        let day: Day
        let target: TrainerTarget
        let structure: [Int: TrainerDayKind]
        let weekMeters: [Int]
    }

    static func make(plan: TrainerPlan, version: TrainerVersion?) -> UUID {
        guard let version, let content = content(plan: plan, version: version) else { return UUID() }
        var bytes = Array(SHA256.hash(data: Data("\(version.number)|".utf8) + content).prefix(16))
        bytes[6] = (bytes[6] & 0x0F) | 0x80
        bytes[8] = (bytes[8] & 0x3F) | 0x80
        return bytes.withUnsafeBytes { NSUUID(uuidBytes: $0.bindMemory(to: UInt8.self).baseAddress) as UUID }
    }

    private static func content(plan: TrainerPlan, version: TrainerVersion) -> Data? {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        guard version.trigger == .created else {
            guard let trigger = try? encoder.encode(version.trigger) else { return nil }
            let first = plan.versions.first?.createdAt.timeIntervalSince1970 ?? 0
            return Data("\(Int64((first * 1_000).rounded()))|".utf8) + trigger
        }
        return try? encoder.encode(Created(
            day: Day.today(now: version.createdAt), target: plan.target, structure: plan.structure, weekMeters: plan.weeks.map { Int($0.plannedMeters.rounded()) }
        ))
    }
}
