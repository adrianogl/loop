import SwiftUI

struct RaceTextView: View {
    let summary: CompletedRaceSummary
    @Environment(AppModel.self) private var app
    @State private var source: PageSource?
    @State private var phases: [RacePhaseReading] = []

    var body: some View {
        VStack(spacing: 0) {
            if let source { RaceTextContent(summary: summary, phases: phases, page: app.pages.written(source)) }
        }
        .task(id: summary) {
            let extra = await app.raceFacts(summary)
            guard !Task.isCancelled else { return }
            let loaded = PageSource.race(summary, extra: extra)
            phases = PageSource.phases(summary, climbs: extra.climbs)
            source = loaded
            await app.pages.open(loaded)
        }
    }
}
