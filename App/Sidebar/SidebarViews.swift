import SwiftUI

struct SidebarPanel: View {
    @Binding var section: AppSection
    let close: () -> Void
    let open: (String) -> Void
    @Environment(AppModel.self) private var model

    private typealias C = SidebarConstants

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            SidebarHeader(close: close)
            ScrollView {
                VStack(alignment: .leading, spacing: C.groupSpacing) {
                    VStack(spacing: C.rowSpacing) {
                        ForEach(C.sections) { item in
                            SidebarRow(title: item.title, systemImage: item.systemImage, iconColor: BrandColors.accent,
                                       badge: item == .today ? model.todayReadinessScore.map(String.init) : nil,
                                       selected: section == item) { section = item }
                        }
                    }
                    VStack(alignment: .leading, spacing: C.rowSpacing) {
                        Text(C.planTitle)
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(BrandColors.dim)
                            .padding(.horizontal, C.rowPadding)
                            .padding(.bottom, C.sectionTitleBottom)
                            .accessibilityAddTraits(.isHeader)
                        ForEach(C.shortcuts) { shortcut in
                            SidebarRow(title: shortcut.title, systemImage: shortcut.systemImage, iconColor: BrandColors.text,
                                       badge: nil, selected: false) { open(shortcut.url) }
                        }
                    }
                    if let summary = SidebarWeekText.summary(model.trainer) {
                        SidebarWeekCard(summary: summary)
                    }
                    SidebarRaceCard()
                }
                .padding(.top, C.groupSpacing)
                .padding(.bottom, C.panelPadding)
            }
            .scrollIndicators(.hidden)
            SidebarProfileLane(selected: section == .more) { section = .more }
        }
        .padding(C.panelPadding)
        .frame(width: C.panelWidth)
        .frame(maxHeight: .infinity)
        .glassEffect(.regular, in: .rect(cornerRadius: C.panelRadius))
        .padding(C.panelInset)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(C.panelLabel)
    }
}

struct SidebarHeader: View {
    let close: () -> Void

    private typealias C = SidebarConstants

    var body: some View {
        HStack(spacing: C.logoSpacing) {
            BrandIcon(size: C.iconSize)
            LoopWordmark(size: C.wordmarkSize)
            Spacer(minLength: 0)
            SidebarToggleButton(isOpen: true, action: close)
        }
        .padding(.leading, C.rowPadding)
        .accessibilityElement(children: .contain)
    }
}

struct SidebarToggleButton: View {
    let isOpen: Bool
    let action: () -> Void

    private typealias C = SidebarConstants

    var body: some View {
        Button(action: action) {
            Image(systemName: C.toggleImage)
                .font(.body.weight(.medium))
                .foregroundStyle(BrandColors.text)
                .frame(width: C.toggleSize, height: C.toggleSize)
        }
        .buttonStyle(.plain)
        .glassEffect(.regular.interactive(), in: .circle)
        .keyboardShortcut(KeyEquivalent(C.toggleShortcut), modifiers: [.command, .control])
        .accessibilityLabel(isOpen ? C.hidePanel : C.showPanel)
    }
}

struct SidebarRow: View {
    let title: String
    let systemImage: String
    let iconColor: Color
    let badge: String?
    let selected: Bool
    let action: () -> Void

    private typealias C = SidebarConstants

    var body: some View {
        Button(action: action) {
            HStack(spacing: C.rowPadding) {
                Image(systemName: systemImage)
                    .foregroundStyle(iconColor)
                    .frame(width: C.rowIconWidth)
                Text(title)
                    .font(.body.weight(selected ? .semibold : .regular))
                    .foregroundStyle(BrandColors.text)
                Spacer(minLength: 0)
                if let badge {
                    Text(badge)
                        .font(.subheadline)
                        .monospacedDigit()
                        .foregroundStyle(BrandColors.dim)
                }
            }
            .padding(.horizontal, C.rowPadding)
            .frame(height: C.rowHeight)
            .background(selected ? BrandColors.iconTile : Color.clear, in: .rect(cornerRadius: C.rowRadius))
            .contentShape(.rect(cornerRadius: C.rowRadius))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

struct SidebarWeekCard: View {
    let summary: SidebarWeekSummary

    private typealias C = SidebarConstants

    var body: some View {
        SidebarCard {
            DSSectionTitle(C.weekTitle)
            Text(SidebarWeekText.kilometers(summary))
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(BrandColors.text)
                .monospacedDigit()
            Capsule().fill(BrandColors.line)
                .frame(height: C.progressHeight)
                .overlay(alignment: .leading) {
                    GeometryReader { proxy in
                        Capsule().fill(BrandColors.accent).frame(width: proxy.size.width * summary.progress)
                    }
                }
            Text(SidebarWeekText.workouts(summary))
                .font(.caption)
                .foregroundStyle(BrandColors.dim)
            if let next = summary.next {
                Text(next)
                    .font(.caption)
                    .foregroundStyle(BrandColors.dim)
                    .lineLimit(2)
            }
        }
    }
}

struct SidebarCard<Content: View>: View {
    @ViewBuilder var content: Content

    private typealias C = SidebarConstants

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.tight) { content }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(C.rowPadding)
            .background(BrandColors.card.opacity(C.cardOpacity), in: .rect(cornerRadius: C.rowRadius))
    }
}
