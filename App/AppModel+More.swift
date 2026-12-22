import Foundation

extension AppModel {
    var garminConnected: Bool { garminAccount.isSignedIn || hasKey }

    func moreConnectionState(_ item: MoreItem, defaults: UserDefaults = AccountScope.current.defaults) -> MoreConnectionState? {
        switch item {
        case .garmin:
            MoreStatus.connection(connected: garminConnected, lost: lostConnection(.garmin, defaults: defaults), required: watchKind?.usesGarmin != false)
        case .strava:
            MoreStatus.connection(connected: strava.status.connected, lost: lostConnection(.strava, defaults: defaults), required: false)
        case .mfit:
            mfitAccount.isSignedIn && trainer.isMFITPaused ? .paused : MoreStatus.connection(connected: mfitAccount.isSignedIn, lost: false, required: false)
        default:
            nil
        }
    }

    var moreNeedsAttention: Bool {
        let items = MoreItem.allCases.filter { $0 != .garmin || watchKind?.usesGarmin != false }
        return MoreStatus.needsAttention(items.compactMap { moreConnectionState($0) })
    }

    private func lostConnection(_ source: ConnectionSource, defaults: UserDefaults) -> Bool {
        defaults.bool(forKey: ConnectionNotifierConstants.notifiedKeyPrefix + source.rawValue)
    }
}
