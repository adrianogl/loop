import Insights

struct WorkoutSenderInputs {
    let cache: StrengthProgramCache
    let loads: [LiveStrengthLoadHistory]
    let suggested: [String: Double]
    let bodyweight: Set<String>
    let prefs: TrainerStrengthPrefs

    init(cache: StrengthProgramCache = StrengthProgramStore().load(), live: StrengthLiveStore = StrengthLiveStore(), prefs: TrainerStrengthPrefs = TrainerStrengthPrefsStore().load()) {
        self.cache = cache
        loads = cache.loads.map { LiveStrengthLoadHistory(key: $0.key, day: $0.day, loads: $0.loads) }
        suggested = live.nextLoads()
        bodyweight = live.bodyweightKeys()
        self.prefs = prefs
    }
}
