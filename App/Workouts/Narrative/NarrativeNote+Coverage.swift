import Foundation
import Insights

extension NarrativeNote {
    private typealias C = NarrativeNoteConstants

    init(_ recommendation: DetailedRecommendation) {
        self.init(title: recommendation.title, sentences: Self.sentences(recommendation.reason), topics: C.recommendationTopics[recommendation.kind] ?? [])
    }

    var text: String { Self.joined([title] + sentences) }

    func missing(from texts: [String], section: String) -> String? {
        let known = known(texts, section: section)
        let showsTitle = !title.isEmpty && !isCovered(by: known) && !Self.isWritten(title, in: known)
        var missing = showsTitle ? [title] : []
        var isPreviousMissing = true
        for sentence in sentences {
            isPreviousMissing = C.explanations.contains(sentence) ? isPreviousMissing : !Self.isWritten(sentence, in: known)
            if isPreviousMissing { missing.append(sentence) }
        }
        return missing.isEmpty ? nil : Self.joined(missing)
    }

    func missingStep(from texts: [String], steps: String) -> NarrativePart? {
        guard !isCovered(by: known(Self.sentences(steps), section: "")) else { return nil }
        let known = known(texts, section: "")
        return NarrativePart(title: title, text: Self.joined(sentences.filter { !Self.isWritten($0, in: known) }))
    }

    private func isCovered(by known: Set<String>) -> Bool {
        let measured = ([title] + sentences).filter { !Self.values($0).isEmpty }
        return !measured.isEmpty && measured.allSatisfy { Self.isWritten($0, in: known) }
    }

    private func known(_ texts: [String], section: String) -> Set<String> {
        let related = texts.filter { text in topics.contains { text.localizedStandardContains($0) } }
        return Set((related + [section]).flatMap(Self.values))
    }

    private static func isWritten(_ sentence: String, in known: Set<String>) -> Bool {
        let values = values(sentence)
        return !values.isEmpty && known.isSuperset(of: values)
    }

    private static func values(_ text: String) -> Set<String> {
        Set(text.matches(of: C.value).map { String($0.output).replacing(C.paceUnit, with: "").replacing(C.wholeDecimal, with: "").replacing(" ", with: "") })
    }

    static func sentences(_ text: String) -> [String] {
        text.replacing(C.sentenceEnd) { String($0.output) + "\n" }.split(whereSeparator: \.isNewline).map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
    }

    private static func joined(_ sentences: [String]) -> String {
        sentences.filter { !$0.isEmpty }.map { $0.last.map { ".!?".contains($0) } == true ? $0 : $0 + "." }.joined(separator: " ")
    }
}
