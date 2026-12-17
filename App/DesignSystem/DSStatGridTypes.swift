import Foundation

struct DSStatItem: Identifiable {
    let value: String
    let caption: String

    var id: String { caption }
}
