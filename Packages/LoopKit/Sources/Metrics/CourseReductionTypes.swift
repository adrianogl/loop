struct CourseReductionVertex {
    let place: PlanePoint
    let altitude: Double?
    let meters: Double
}

struct CourseReductionGap {
    let start: Int
    let end: Int
    let index: Int
    let error: Double
}
