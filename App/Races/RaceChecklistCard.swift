import SwiftUI

struct RaceChecklistCard: View {
    let items: [ChecklistItem]
    let blockStart: String?

    private typealias C = RacesConstants

    private var done: [ChecklistItem] { items.filter { $0.status == .ok } }
    private var open: [ChecklistItem] { items.filter { $0.status == .attention || $0.status == .missing } }
    private var waiting: [ChecklistItem] { items.filter { $0.status == .waiting } }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            RaceSectionHeader(title: C.readySection, detail: String(format: C.checklistCountFormat, done.count, items.count))
            HStack(spacing: DSSpacing.s1) {
                ForEach(done + open + waiting) { capsule($0.status) }
            }
            .padding(.top, DSSpacing.s2)
            .padding(.bottom, DSSpacing.s4)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(RacesText.checklistSpoken(done: done.count, open: open.count, waiting: waiting.count))
            ForEach(open) { item in
                lane(item) {
                    Text(item.status == .attention ? C.checklistAttentionMark : C.checklistMissingMark)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(BrandColors.attentionText)
                }
            }
            if !done.isEmpty {
                DSFold(title: String(format: C.checklistDoneFormat, done.count)) {
                    VStack(spacing: 0) {
                        ForEach(done) { item in
                            lane(item) {
                                Text(C.okMark).font(.subheadline.weight(.bold)).foregroundStyle(BrandColors.accent)
                            }
                        }
                    }
                }
            }
            if let blockStart, !waiting.isEmpty {
                DSLane(title: RacesText.waitingTitle(waiting.count, start: blockStart), detail: RacesText.waitingDetail(waiting))
            }
        }
    }

    private func lane<Mark: View>(_ item: ChecklistItem, @ViewBuilder mark: () -> Mark) -> some View {
        DSLane(title: item.title, detail: item.detail, trailing: mark)
    }

    @ViewBuilder
    private func capsule(_ status: ChecklistStatus) -> some View {
        Group {
            switch status {
            case .ok: Capsule().fill(BrandColors.accentFill)
            case .attention, .missing: Capsule().fill(BrandColors.attention)
            case .waiting: Capsule().strokeBorder(BrandColors.dim, style: StrokeStyle(lineWidth: 1, dash: DSGoalBlockConstants.dash)).opacity(DSGoalBlockConstants.emptyOpacity)
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: DSGoalBarConstants.height)
    }
}

struct RaceSectionHeader: View {
    let title: String
    var detail: String?

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: DSSpacing.s2) {
            DSSectionTitle(title)
            if let detail {
                Text(detail).font(.subheadline).foregroundStyle(BrandColors.dim).fixedSize()
            }
        }
    }
}
