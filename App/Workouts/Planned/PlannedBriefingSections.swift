import SwiftUI
import WorkoutAnalysis

extension PlannedBriefing {
    var contextItems: [DSStatItem] { context.map { DSStatItem(value: $0.value, caption: $0.label) } }
}

struct PlannedTitledSection<Content: View>: View {
    let title: String
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.sectionBottom) {
            DSSectionTitle(title)
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct PlannedFootnote: View {
    let text: String

    var body: some View {
        Text(text).font(.footnote).foregroundStyle(BrandColors.dim).fixedSize(horizontal: false, vertical: true)
    }
}

struct PlannedExpectedSection: View {
    let expected: PlannedExpected?

    var body: some View {
        if let expected {
            PlannedTitledSection(title: PlannedViewConstants.expected) {
                DSLaneGroup {
                    ForEach(expected.rows, id: \.label) { DSLane(title: $0.label, value: $0.value) }
                }
                if let note = expected.goalNote { PlannedFootnote(text: note) }
            }
        }
    }
}

struct PlannedAttentionSection: View {
    let items: [BriefingItem]

    var body: some View {
        if !items.isEmpty {
            PlannedTitledSection(title: PlannedViewConstants.attention) { PlannedBriefingList(items: items) }
        }
    }
}

struct PlannedPlanBSection: View {
    let items: [BriefingItem]

    var body: some View {
        PlannedTitledSection(title: PlannedViewConstants.planB) { PlannedBriefingList(items: items) }
    }
}

struct PlannedPreviousSection: View {
    let briefing: PlannedBriefing

    private typealias C = PlannedViewConstants

    var body: some View {
        if !briefing.previous.isEmpty {
            PlannedTitledSection(title: C.previous) { runs }
        }
    }

    private var runs: some View {
        let longest = briefing.previous.map(\.kilometers).max() ?? 1
        return VStack(alignment: .leading, spacing: DSSpacing.s2) {
            ForEach(Array(briefing.previous.enumerated()), id: \.offset) { _, run in
                HStack(spacing: DSSpacing.s3) {
                    Text(run.day.chartDate.formatted(.dateTime.day().month(.abbreviated).locale(WorkoutConstants.locale)))
                        .font(.subheadline).lineLimit(1).fixedSize().frame(width: C.previousDateColumn, alignment: .leading)
                    GeometryReader { proxy in
                        Capsule().fill(BrandColors.track)
                            .overlay(alignment: .leading) {
                                Capsule().fill(BrandColors.neutralBar).frame(width: proxy.size.width * run.kilometers / longest)
                            }
                    }
                    .frame(height: C.previousBarHeight)
                    Text("\(TodayText.decimal(run.kilometers, fractionDigits: 1)) km").font(BrandFonts.number(14)).frame(width: C.previousValueColumn, alignment: .trailing)
                    Text(WorkoutFormat.clock(run.paceSecondsPerKm)).font(BrandFonts.number(14)).frame(width: C.previousPaceColumn, alignment: .trailing)
                }
                .foregroundStyle(BrandColors.text)
            }
            if let note = briefing.previousNote { PlannedFootnote(text: note) }
        }
    }
}

struct PlannedCarrySection: View {
    let items: [String]
    @State private var packed: Set<String> = []

    var body: some View {
        PlannedTitledSection(title: PlannedViewConstants.carry) {
            DSFlowLayout(spacing: PlannedViewConstants.carrySpacing) {
                ForEach(items, id: \.self) { item in
                    let isPacked = packed.contains(item)
                    Button {
                        if isPacked { packed.remove(item) } else { packed.insert(item) }
                    } label: {
                        Label(item, systemImage: isPacked ? "checkmark.circle.fill" : "circle")
                            .font(.subheadline)
                            .foregroundStyle(isPacked ? BrandColors.accent : BrandColors.text)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}

struct PlannedRaceNoteSection: View {
    let note: String?

    var body: some View {
        if let note {
            PlannedTitledSection(title: PlannedViewConstants.race) {
                Text(note).font(.subheadline).foregroundStyle(BrandColors.text).fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

private struct PlannedBriefingList: View {
    let items: [BriefingItem]

    private typealias C = PlannedViewConstants

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s3) {
            ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                HStack(alignment: .firstTextBaseline, spacing: DSSpacing.s3) {
                    Text(mark(item.tone)).font(.subheadline.weight(.bold)).foregroundStyle(color(item.tone)).frame(width: C.markWidth, alignment: .leading)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(item.title).font(.subheadline.weight(.semibold)).foregroundStyle(BrandColors.text)
                        Text(item.detail).font(.footnote).foregroundStyle(BrandColors.dim).fixedSize(horizontal: false, vertical: true)
                    }
                }
                .accessibilityElement(children: .combine)
            }
        }
    }

    private func color(_ tone: BriefingTone) -> Color {
        switch tone {
        case .good: BrandColors.accent
        case .info: BrandColors.dim
        case .warn: BrandColors.attentionText
        case .bad: BrandColors.danger
        }
    }

    private func mark(_ tone: BriefingTone) -> String {
        switch tone {
        case .good: C.goodMark
        case .info: C.infoMark
        case .warn: C.warnMark
        case .bad: C.badMark
        }
    }
}
