import Foundation

enum DetailedNarrativePairs {
    private typealias C = DetailedNarrativePairsConstants
    private typealias F = DetailedNarrativeFactsConstants

    static func agree(_ text: String, facts: [String]) -> Bool {
        let known = Known(facts: facts)
        let plain = text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
        return pairs(plain).allSatisfy(known.has)
    }

    private struct Pair {
        let number: Int
        let isKilometer: Bool
        let pace: String
    }

    private struct Known {
        var ordinals: [Int: Set<String>] = [:]
        var kilometers: [Int: Set<String>] = [:]

        init(facts: [String]) {
            for fact in facts {
                if fact.hasPrefix(F.repeatPacePrefix) || fact.hasPrefix(F.lapPacePrefix) {
                    for match in fact.matches(of: /(\d+)º (\d+:\d{2})/) { ordinals[Int(match.1) ?? 0, default: []].insert(String(match.2)) }
                } else if fact.hasPrefix(F.kilometerPacePrefix) {
                    for match in fact.matches(of: /km (\d+) (\d+:\d{2})/) { kilometers[Int(match.1) ?? 0, default: []].insert(String(match.2)) }
                }
            }
        }

        func has(_ pair: Pair) -> Bool {
            let table = pair.isKilometer ? kilometers : ordinals
            return table.isEmpty || table[pair.number]?.contains(pair.pace) == true
        }
    }

    private static func pairs(_ text: String) -> [Pair] {
        let direct = matches(C.referenceThenPace, in: text).compactMap { groups -> Pair? in
            guard groups[0] == nil, groups[1] == nil else { return nil }
            return pair(Array(groups[7 ..< 12]), pace: groups[12])
        }
        let inverted = matches(C.paceThenReference, in: text).compactMap { groups -> Pair? in
            guard groups[0] == nil else { return nil }
            return pair(Array(groups[2 ..< 7]), pace: groups[1])
        }
        return direct + inverted
    }

    private static func pair(_ reference: [String?], pace: String?) -> Pair? {
        let number = (reference[0] ?? reference[4]).flatMap(Int.init) ?? reference[2].flatMap { C.ordinalWords[$0] }
        guard let number, let pace else { return nil }
        let noun = reference[1] ?? reference[3]
        return Pair(number: number, isKilometer: reference[4] != nil || noun.map(C.kilometerNouns.contains) == true, pace: pace)
    }

    private static func matches(_ pattern: String, in text: String) -> [[String?]] {
        guard let expression = try? NSRegularExpression(pattern: pattern) else { return [] }
        return expression.matches(in: text, range: NSRange(text.startIndex..., in: text)).map { match in
            (1 ..< match.numberOfRanges).map { Range(match.range(at: $0), in: text).map { String(text[$0]) } }
        }
    }
}
