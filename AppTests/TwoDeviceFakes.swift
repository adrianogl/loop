import Foundation
import GarminAPI
import Insights
import LoopCore
import Storage
import SwiftData
import Sync
@testable import loop

@MainActor final class FakeCloud {
    var isOffline = false
    var hasLeaseRoute = true
    var refusesPushAfterLease = false
    var isOverQuota = false
    var clock = Date(timeIntervalSince1970: 1_800_000_000)
    private(set) var lease: (holder: String, expiresAt: Date, takenOver: Bool)?
    private(set) var leaseCalls: [String] = []
    private(set) var weeklyEmails: [String] = []
    private(set) var weeklyEmailCalls = 0
    private(set) var planEmails: [String] = []
    private(set) var planEmailCalls = 0
    private var records: [String: [String: Any]] = [:]
    private var seq: Int64 = 0

    func blob(_ id: String) -> [String: Any]? { records["preference|" + id] }

    func handle(_ request: URLRequest) throws -> FakeSyncServer.Reply {
        guard !isOffline else { return .offline }
        let body = request.httpBody.flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: Any] } ?? [:]
        let query = URLComponents(url: request.url!, resolvingAgainstBaseURL: false)?.queryItems ?? []
        switch "\(request.httpMethod ?? "") \(request.url?.path ?? "")" {
        case "POST /api/v1/changes": return try push(body)
        case "GET /api/v1/changes": return try pull(since: Int64(query.first { $0.name == "since" }?.value ?? "0") ?? 0)
        case "POST /api/v1/send-lease": return acquire(holder: body["holder"] as? String ?? "", ttl: body["ttlSeconds"] as? Double ?? 0, renew: body["renew"] as? Bool ?? false)
        case "DELETE /api/v1/send-lease": return release(holder: query.first { $0.name == "holder" }?.value ?? "")
        case "POST /api/v1/weekly-email":
            weeklyEmailCalls += 1
            return claim(body["weekStart"] as? String ?? "", in: &weeklyEmails)
        case "POST /api/v1/plan-change-email":
            planEmailCalls += 1
            return claim(body["eventId"] as? String ?? "", in: &planEmails)
        default: return .status(404, #"{"error":"not_found"}"#)
        }
    }

    func seizeLease(holder: String, expiresIn seconds: TimeInterval) {
        lease = (holder, clock.addingTimeInterval(seconds), false)
    }

    private func claim(_ id: String, in sent: inout [String]) -> FakeSyncServer.Reply {
        guard !sent.contains(id) else { return .status(200, #"{"sent":false,"reason":"already_sent"}"#) }
        sent.append(id)
        return .status(200, #"{"sent":true}"#)
    }

    private func acquire(holder: String, ttl: Double, renew: Bool) -> FakeSyncServer.Reply {
        guard hasLeaseRoute else { return .status(404, #"{"error":"not_found"}"#) }
        leaseCalls.append((renew ? "renova " : "pega ") + holder)
        let expiresAt = clock.addingTimeInterval(ttl)
        if let lease, lease.holder == holder {
            self.lease = (holder, expiresAt, lease.takenOver)
        } else if !renew, lease.map({ $0.expiresAt <= clock }) ?? true {
            lease = (holder, expiresAt, lease != nil)
        } else {
            return .status(200, #"{"granted":false,"takenOver":false,"expiresAt":null}"#)
        }
        return .status(200, #"{"granted":true,"takenOver":\#(lease?.takenOver == true),"expiresAt":"2026-12-26T12:00:00.000Z"}"#)
    }

    private func release(holder: String) -> FakeSyncServer.Reply {
        leaseCalls.append("libera " + holder)
        guard lease?.holder == holder else { return .status(200, #"{"released":false}"#) }
        lease = nil
        return .status(200, #"{"released":true}"#)
    }

    private func push(_ body: [String: Any]) throws -> FakeSyncServer.Reply {
        if refusesPushAfterLease, lease != nil { return .status(500, "{}") }
        if isOverQuota { return .status(413, #"{"error":"quota_exceeded"}"#) }
        var ignored: [[String: Any]] = []
        for record in body["records"] as? [[String: Any]] ?? [] {
            let kind = record["kind"] as? String ?? ""
            let id = record["id"] as? String ?? ""
            if let current = records[kind + "|" + id]?["updatedAt"] as? String, current >= record["updatedAt"] as? String ?? "" {
                ignored.append(["kind": kind, "id": id])
                continue
            }
            seq += 1
            var stored = record
            stored["seq"] = seq
            records[kind + "|" + id] = stored
        }
        return .status(200, try json(["cursor": seq, "ignored": ignored]))
    }

    private func pull(since cursor: Int64) throws -> FakeSyncServer.Reply {
        let page = records.values.filter { $0["seq"] as? Int64 ?? 0 > cursor }.sorted { $0["seq"] as? Int64 ?? 0 < $1["seq"] as? Int64 ?? 0 }
        return .status(200, try json(["records": page, "cursor": max(seq, cursor), "hasMore": false]))
    }

    private func json(_ value: [String: Any]) throws -> String {
        String(decoding: try JSONSerialization.data(withJSONObject: value), as: UTF8.self)
    }
}

@MainActor final class FakeGarminCalendar {
    struct Workout: Equatable {
        let id: Int64
        let title: String
        var day: String?
    }

    private(set) var workouts: [Workout] = []
    private(set) var createdCount = 0
    private(set) var deleted: [Int64] = []
    var diesAfterCreating: Int?
    var hidesCalendar = false
    var refusesDelete = false
    private(set) var deleteCalls = 0
    var onDelete: () async throws -> Void = {}
    var onCreate: () async -> Void = {}
    var onCreated: () async throws -> Void = {}
    var onSchedule: () async throws -> Void = {}
    var onScheduled: () async throws -> Void = {}
    private var nextId: Int64 = 100

    var scheduled: [String] { workouts.compactMap { workout in workout.day.map { "\($0) \(workout.title)" } }.sorted() }

    func add(title: String, day: String) -> Int64 {
        nextId += 1
        workouts.append(Workout(id: nextId, title: title, day: day))
        return nextId
    }

    func handle(_ request: URLRequest) async throws -> FakeSyncServer.Reply {
        let path = request.url!.path
        let last = Int64(request.url!.lastPathComponent) ?? 0
        let isDead = diesAfterCreating.map { createdCount >= $0 } ?? false
        guard !isDead else { return .offline }
        switch request.httpMethod {
        case "GET" where path.contains("/calendar-service/"):
            return hidesCalendar ? .status(500, "{}") : .status(200, try calendar(path))
        case "POST" where path.hasSuffix("/workout-service/workout"):
            await onCreate()
            let body = try JSONSerialization.jsonObject(with: request.httpBody ?? Data()) as? [String: Any]
            nextId += 1
            workouts.append(Workout(id: nextId, title: body?["workoutName"] as? String ?? "", day: nil))
            let created = nextId
            try await onCreated()
            return .status(200, #"{"workoutId":\#(created)}"#)
        case "POST" where path.contains("/workout-service/schedule/"):
            let body = try JSONSerialization.jsonObject(with: request.httpBody ?? Data()) as? [String: String]
            try await onSchedule()
            if let index = workouts.firstIndex(where: { $0.id == last }) { workouts[index].day = body?["date"] }
            createdCount += 1
            try await onScheduled()
            return diesAfterCreating == createdCount ? .offline : .status(200, "{}")
        case "DELETE":
            deleteCalls += 1
            if refusesDelete { return .status(500, "{}") }
            try await onDelete()
            deleted.append(last)
            workouts.removeAll { $0.id == last }
            return .status(200, "{}")
        default:
            return .status(200, "{}")
        }
    }

    private func calendar(_ path: String) throws -> String {
        let parts = path.split(separator: "/")
        let prefix = String(format: "%04d-%02d", Int(parts[parts.count - 3]) ?? 0, (Int(parts[parts.count - 1]) ?? 0) + 1)
        let items: [[String: Any]] = workouts.compactMap { workout in
            guard let day = workout.day, day.hasPrefix(prefix) else { return nil }
            return ["id": workout.id * 10, "itemType": "workout", "title": workout.title, "date": day, "workoutId": workout.id, "sportTypeKey": "running"]
        }
        return String(decoding: try JSONSerialization.data(withJSONObject: ["calendarItems": items]), as: UTF8.self)
    }
}

@MainActor struct FakeDevice {
    let app: AppModel
    let defaults: UserDefaults
    let holder: String

    static func make(isPhone: Bool, cloud: FakeCloud, garmin: FakeGarminCalendar?, today: Day, plan: TrainerPlan?, hasAccount: Bool = true, firstLoadCompleted: Bool = true, prepare: (UserDefaults) -> Void = { _ in }) throws -> FakeDevice {
        let defaults = UserDefaults(suiteName: "two-devices-\(UUID().uuidString)")!
        NotificationPreferences(defaults: defaults).set(.weekOnWatch, false)
        TrainerSendStore(defaults: defaults).save(TrainerSendSettings(runFromTrainer: true, auto: .run))
        WatchKind.garmin.store(in: defaults)
        prepare(defaults)
        let container = try TrainingSchema.container(inMemory: true)
        let state = SyncState()
        state.firstLoadCompleted = firstLoadCompleted
        state.lastSync = .now
        container.mainContext.insert(state)
        try container.mainContext.save()
        let store = TrainerStore(url: FileManager.default.temporaryDirectory.appending(path: "two-devices-\(UUID().uuidString).json"), defaults: defaults)
        if let plan { try store.save(plan) }
        let server = HookServer { try cloud.handle($0) }
        let url = URL(string: "https://sync.example.test")!
        let session = GarminAccountSession(accessToken: "a", refreshToken: nil, clientId: "c", expiresAt: .distantFuture)
        let garminText = garmin == nil ? nil : String(decoding: try JSONEncoder().encode(session), as: UTF8.self)
        let holder = isPhone ? "11111111-1111-4111-8111-111111111111" : "22222222-2222-4222-8222-222222222222"
        let app = AppModel(
            container: container, account: AccountModel(store: MemoryKeyStore(hasAccount ? "sessao" : nil), transport: server, baseURL: url, defaults: defaults),
            keyStore: MemoryKeyStore(), transport: server, remoteKeyStore: MemoryKeyStore(), watchTokenStore: MemoryKeyStore(),
            garminSessionStore: MemoryKeyStore(garminText), mfitTokenStore: MemoryKeyStore(), geminiKeyStore: MemoryKeyStore(), remoteDefaults: defaults,
            trainerStore: store, remoteBaseURL: url, autoSyncEnabled: true, appleWriter: AppleTextWriter(isAvailable: { false }, respond: { _, _ in nil }),
            garminTransport: { HookServer { try await garmin?.handle($0) ?? .offline } }, garminSends: GarminSendCoordinator(isPhone: isPhone),
            sendLeaseHolder: holder, today: { today }
        )
        app.garminAccount.link = nil
        app.watchKind = .garmin
        app.trainer.garminSends.now = { cloud.clock }
        app.trainer.garminSends.busyRetryDelay = .milliseconds(20)
        return FakeDevice(app: app, defaults: defaults, holder: holder)
    }

    var records: [String: TrainerSentRecord] { TrainerSendStore(defaults: defaults).records() }
    var publishedWeek: Day? { WeeklyPublishStore(defaults: defaults).publishedWeek() }

    func finishRun(_ id: Int64, daysAgo: Int, threshold: Int) throws {
        let context = app.container.mainContext
        let day = Day.today().adding(days: -daysAgo)
        let record = ActivityRecord(activityId: id, typeKey: "running", name: "Rodagem", start: day.chartDate)
        record.fitProcessed = true
        context.insert(record)
        try context.delete(model: ThresholdHistoryRecord.self)
        context.insert(ThresholdHistoryRecord(sport: SyncConstants.thresholdEstimateSport, day: day.iso, heartRate: threshold))
        try context.save()
    }

    func setLastActivitySync(_ date: Date) throws {
        let context = app.container.mainContext
        try context.fetch(FetchDescriptor<SyncState>()).forEach { $0.lastSync = date }
        try context.save()
    }

    func autoSend() async {
        await app.trainer.autoSend(client: app.garminAccount.client)
    }

    func publish(_ now: Date) async {
        await app.publishWeekIfDue(now: now)
        await app.finishWeeklyEmail()
    }

    func closings(week index: Int) -> Int {
        app.trainer.plan?.versions.filter { $0.trigger == .weekEnded(index) }.count ?? 0
    }
}
