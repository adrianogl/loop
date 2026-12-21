import Foundation

struct DSSegmentOption<Value: Hashable & Sendable>: Identifiable, Sendable {
    let value: Value
    let title: String
    var isEnabled = true

    var id: Value { value }
}
