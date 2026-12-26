import Storage

struct DetailedMatrixCase {
    let name: String
    let records: [ActivityRecord]
    var goals: [GoalRecord] = [GoalRecord(kind: .time, distanceKm: 10, targetSeconds: 2_400)]
    var readiness: Int? = 72
    var plannedMeters: Double?
}
