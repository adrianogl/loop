import Foundation
import LoopCore

extension AppModel {
    func setMFITPaused(_ paused: Bool, until end: Day? = nil) {
        let store = MFITPauseStore(defaults: trainer.defaults)
        let pauses = store.load()
        store.save(paused ? pauses.pausing(from: trainer.currentDay, until: end) : pauses.resuming(on: trainer.currentDay))
        remoteSync.scheduleSync()
        if !paused { StrengthProgramSync.reset() }
        reloadMFITPauses()
    }

    func reloadMFITPauses() {
        guard trainer.reloadMFITPauses() else { return }
        mfitAccount.programChanged()
        trainer.scheduleNoticeRefresh()
        WorkoutSender.send(trainer: trainer, today: trainer.currentDay)
        Task {
            if trainer.isMFITPaused { await mfitChanges.cancelPending() }
            await gamification.refresh(trainer: trainer, container: container)
            if watchKind == .garmin { await trainer.autoSend(client: garminAccount.client) }
            await republishWatchReadiness()
        }
    }
}
