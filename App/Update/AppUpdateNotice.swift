import SwiftUI

struct AppUpdateNotice: View {
    let update: AppUpdate
    let openSettings: () -> Void
    let dismiss: () -> Void

    var body: some View {
        DSNotice(tone: .attention, title: AppUpdateText.title(update), text: AppUpdateText.noticeText(update)) {
            ForEach(update.highlights, id: \.self) { highlight in
                AppHighlightRow(highlight: highlight)
            }
            HStack(spacing: DSSpacing.s4) {
                Button(AppUpdateText.openSettings, action: openSettings)
                Button(AppUpdateText.dismiss, action: dismiss)
            }
            .buttonStyle(.ds(.text))
        }
    }
}
