enum DetailedNarrativeKey {
    static func make(_ activityId: Int64) -> String {
        "\(DetailedNarrativeConstants.storeKey).\(activityId)"
    }
}
