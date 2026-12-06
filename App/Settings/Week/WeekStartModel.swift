import Foundation
import GarminAPI
import Observation
import TrainingCore

@MainActor @Observable final class WeekStartModel {
    private typealias C = WeekStartConstants

    private(set) var start: WeekStart
    private(set) var garmin = WeekGarminStatus.unknown
    private(set) var garminStart: WeekStart?

    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let now: () -> Date
    @ObservationIgnored private let publish: (WeekStart) -> Void
    @ObservationIgnored var client: (@MainActor () -> GarminAccountClient?)?
    @ObservationIgnored var onChange: (@MainActor () -> Void)?

    init(defaults: UserDefaults, now: @escaping () -> Date = { .now }, publish: @escaping (WeekStart) -> Void = { WeekStart.current = $0 }) {
        self.defaults = defaults
        self.now = now
        self.publish = publish
        let stored = WeekStart.stored(defaults.string(forKey: C.defaultsKey))
        self.start = stored
        self.garminStart = defaults.string(forKey: C.garminSeenDefaultsKey).flatMap(WeekStart.init(rawValue:))
        publish(stored)
    }

    var watchNeedsWeekDoneKm: Bool {
        garminStart != start
    }

    func choose(_ value: WeekStart) async {
        guard value != start else { return }
        defaults.set(value.rawValue, forKey: C.defaultsKey)
        apply(value)
        await pushToGarmin()
    }

    func reloadFromDefaults() async {
        let stored = WeekStart.stored(defaults.string(forKey: C.defaultsKey))
        guard stored != start else { return }
        apply(stored)
        await checkGarmin()
    }

    func checkGarmin() async {
        guard let client = client?() else {
            seen(nil)
            garmin = .notConnected
            return
        }
        if garmin == .unknown || garmin == .notConnected { garmin = .checking }
        do {
            show(try await GarminWeekStart.fetch(client: client))
        } catch {
            seen(nil)
            garmin = .unreadable
        }
    }

    func resolveGarmin() async {
        switch garmin {
        case .differs, .failed: await pushToGarmin()
        default: await checkGarmin()
        }
    }

    private func pushToGarmin() async {
        guard let client = client?() else {
            seen(nil)
            garmin = .notConnected
            return
        }
        garmin = .adjusting
        do {
            try await GarminWeekStart.save(start, client: client)
            seen(start)
            garmin = .matching(now())
        } catch {
            defaults.set(start.rawValue, forKey: C.garminFailedDefaultsKey)
            guard let current = try? await GarminWeekStart.fetch(client: client) else {
                seen(nil)
                garmin = .failed(nil)
                return
            }
            show(current)
        }
    }

    private func show(_ current: WeekStart) {
        seen(current)
        if current == start {
            defaults.removeObject(forKey: C.garminFailedDefaultsKey)
            garmin = .matching(now())
        } else if defaults.string(forKey: C.garminFailedDefaultsKey) == start.rawValue {
            garmin = .failed(current)
        } else {
            garmin = .differs(current)
        }
    }

    private func apply(_ value: WeekStart) {
        start = value
        publish(value)
        onChange?()
    }

    private func seen(_ value: WeekStart?) {
        garminStart = value
        defaults.set(value?.rawValue, forKey: C.garminSeenDefaultsKey)
    }
}
