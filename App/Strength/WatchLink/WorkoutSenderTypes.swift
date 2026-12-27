import Insights

struct WorkoutSenderInputs {
    let cache: StrengthProgramCache
    let loads: [LiveStrengthLoadHistory]
    let records: [String: [StrengthLoadRecord]]
    let bodyweight: Set<String>
    let prefs: TrainerStrengthPrefs

    init(cache: StrengthProgramCache = StrengthProgramStore().load(), live: StrengthLiveStore = StrengthLiveStore(), prefs: TrainerStrengthPrefs = TrainerStrengthPrefsStore().load()) {
        self.cache = cache
        loads = cache.loads.map { LiveStrengthLoadHistory(key: $0.key, day: $0.day, loads: $0.loads) }
        records = TrainerStrengthContextBuilder.history(cache.loads)
        bodyweight = live.bodyweightKeys()
        self.prefs = prefs
    }
}
