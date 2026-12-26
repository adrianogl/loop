import LoopCore
import SwiftUI

struct ClosedWeekTextView: View {
    let start: Day
    @Environment(AppModel.self) private var app
    @State private var source: PageSource?

    var body: some View {
        VStack(spacing: 0) {
            if let source {
                let page = app.pages.written(source)
                WrittenTextView(title: WrittenViewConstants.coachTitle, texts: source.parts.compactMap { page.parts[$0.key] }).padding(.vertical, DSSpacing.s4)
            }
        }
        .task(id: ClosedWeekTextKey(start: start, data: app.dataToken, isOn: app.gemini.isOn)) {
            let loaded = await app.weekSource(start)
            guard !Task.isCancelled, let loaded else { return }
            source = loaded
            await app.pages.open(loaded)
        }
    }
}
