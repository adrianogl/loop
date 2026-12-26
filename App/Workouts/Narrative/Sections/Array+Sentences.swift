extension [[String]] {
    var joinedSentences: [String] { map { $0.filter { !$0.isEmpty }.joined(separator: " ") }.filter { !$0.isEmpty } }
}
