public enum HealthActivityId {
    public static func make(_ hash: UInt64) -> Int64 {
        Int64(bitPattern: (hash & HealthActivityIdConstants.mask) | HealthActivityIdConstants.marker)
    }

    public static func isHealth(_ activityId: Int64) -> Bool {
        UInt64(bitPattern: activityId) & ~HealthActivityIdConstants.mask == HealthActivityIdConstants.marker
    }
}
