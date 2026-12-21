struct FreeRunHeadline: Equatable {
    let primary: String
    let secondary: String?
}

struct FreeRunLane: Equatable, Identifiable {
    let title: String
    let detail: String
    let value: String
    let isNumber: Bool

    var id: String { title }
}
