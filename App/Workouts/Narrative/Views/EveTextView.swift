import LoopCore
import SwiftUI

struct EveTextView: View {
    let input: EvePageInput
    let day: Day
    @Environment(AppModel.self) private var app
    @State private var source: PageSource?

    var body: some View {
        VStack(spacing: 0) {
            if let source { EveTextContent(isToday: day == input.info.day, topics: app.pages.written(source).topics) }
        }
        .task(id: EvePageKey(input: input, isOn: app.gemini.isOn)) {
            let loaded = await app.eveSource(input)
            guard !Task.isCancelled else { return }
            source = loaded
            if let loaded { await app.pages.open(loaded) }
        }
    }
}

struct EveTextContent: View {
    let isToday: Bool
    let topics: [WrittenTopic]

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s3) {
            DSSectionTitle(isToday ? EvePageConstants.titleToday : EvePageConstants.title)
            SummaryTopicsView(topics: topics)
        }
        .dsRuled()
    }
}
