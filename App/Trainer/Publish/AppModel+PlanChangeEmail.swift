import Foundation

extension AppModel {
    private static var isSendingPlanChanges = false

    func sendPendingPlanChangeEmails() async {
        guard autoSyncEnabled, let store = trainer.planChangeEmails, !Self.isSendingPlanChanges else { return }
        Self.isSendingPlanChanges = true
        defer { Self.isSendingPlanChanges = false }
        guard NotificationPreferences(defaults: trainer.defaults).planChangeEmail else { return store.clear() }
        let weekly = WeeklyPublishStore(defaults: trainer.defaults)
        guard let token = account.token, !weekly.isEmailPaused(token: token) else { return }
        let client = WeeklyEmailClient(baseURL: remoteBaseURL, token: token, transport: transport, path: PlanChangeEmailConstants.path)
        for item in store.pending() {
            guard !Task.isCancelled, let body = PlanChangeEmailBuilder.encode(item.email) else { return }
            let response = await client.send(body)
            switch WeeklyEmailBuilder.outcome(status: response.status, body: response.body) {
            case .retry:
                return
            case .unauthorized:
                weekly.pauseEmail(token: token)
                return
            case .unverified:
                weekly.setEmailUnverified(true)
                store.keepNewest()
                return
            case .drop, .disabled:
                store.remove(eventId: item.email.eventId)
            case .done:
                weekly.setEmailUnverified(false)
                store.remove(eventId: item.email.eventId)
            }
        }
    }
}
