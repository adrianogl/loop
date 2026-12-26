import SwiftUI

struct SummaryTopicsView: View {
    let topics: [WrittenTopic]
    var more: [WrittenTopic] = []
    var columns = 1
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var showsMore = false

    private typealias C = SummaryTopicConstants
    private typealias W = WorkoutDetailConstants

    var body: some View {
        let shown = showsMore ? topics + more : topics
        let isWide = columns > 1 && !typeSize.isAccessibilitySize
        let layout = isWide ? AnyLayout(HStackLayout(alignment: .top, spacing: DSSpacing.s6)) : AnyLayout(VStackLayout(alignment: .leading, spacing: DSSpacing.s4))
        VStack(alignment: .leading, spacing: DSSpacing.s4) {
            layout {
                ForEach(Array(shown.enumerated()), id: \.offset) { _, item in
                    row(item.topic).frame(maxWidth: isWide ? .infinity : W.feedbackMaxWidth, alignment: .topLeading)
                }
            }
            if !more.isEmpty {
                Button(showsMore ? W.showLess : String(format: W.showMoreFormat, more.count)) {
                    withAnimation(.snappy) { showsMore.toggle() }
                }
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(BrandColors.accent)
                .buttonStyle(.plain)
            }
            WrittenMarkLabel(sources: shown.map(\.source))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func row(_ topic: SummaryTopic) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: DSSpacing.s2) {
            Text(mark(topic.mark))
                .font(.body.weight(.bold))
                .foregroundStyle(topic.mark == .attention ? BrandColors.attentionText : BrandColors.accent)
                .frame(minWidth: C.markWidth, alignment: .leading)
                .accessibilityLabel(spoken(topic.mark))
            (Text(SummaryHeaderText.sentence(topic.title).unbrokenPace).fontWeight(.bold) + Text(topic.detail.isEmpty ? "" : " " + topic.detail.unbrokenPace))
                .font(.body)
                .foregroundStyle(BrandColors.text)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }

    private func mark(_ mark: SummaryTopicMark) -> String {
        switch mark {
        case .good: C.goodMark
        case .standout: C.standoutMark
        case .attention: C.attentionMark
        }
    }

    private func spoken(_ mark: SummaryTopicMark) -> String {
        switch mark {
        case .good: C.goodSpoken
        case .standout: C.standoutSpoken
        case .attention: C.attentionSpoken
        }
    }
}
