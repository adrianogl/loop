import SwiftUI

struct WrittenMarkLabel: View {
    let sources: [SummaryTopicSource]

    var body: some View {
        if let text = WrittenMark.text(sources) {
            if sources.contains(.gemini) {
                DSAIMark(text: text)
            } else {
                WrittenCaption(text: text)
            }
        }
    }
}

struct WrittenCaption: View {
    let text: String

    var body: some View {
        Text(text).font(.caption2).foregroundStyle(BrandColors.dim).fixedSize(horizontal: false, vertical: true)
    }
}
