import Foundation

enum DetailedContextText {
    private typealias C = DetailedContextConstants

    static func paragraphs(_ source: DetailedNarrativeSource) -> [String] {
        let day = [NarrativeNote.readiness(source)?.text, source.temperature.map { String(format: C.temperatureFormat, Int($0.rounded())) }].compactMap { $0 }
        return [[NarrativeNote.week(source)?.text].compactMap { $0 }, day, [NarrativeNote.goal(source)?.text].compactMap { $0 }].joinedSentences
    }
}
