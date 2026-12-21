import SwiftUI

struct AccentThemePicker: View {
    @Binding var selection: String

    var body: some View {
        ForEach(AccentTheme.allCases) { theme in
            let checked = AccentTheme.stored(selection) == theme
            Button { selection = theme.rawValue } label: {
                DSLane(title: theme.title, detail: theme.subtitle) {
                    Circle()
                        .fill(BrandColors.accentFill)
                        .frame(width: AccentThemeConstants.dotSize, height: AccentThemeConstants.dotSize)
                        .environment(\.accentTheme, theme)
                        .accessibilityHidden(true)
                    Text(DSLaneConstants.checkMark)
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(BrandColors.text)
                        .opacity(checked ? 1 : 0)
                }
                .frame(minHeight: DSLaneConstants.minHeight)
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(checked ? [.isButton, .isSelected] : .isButton)
        }
    }
}

struct AccentThemePreview: View {
    private typealias C = AccentThemeConstants

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s3) {
            HStack(spacing: DSSpacing.s3) {
                DSTrackOval(state: .score(C.previewScore), width: DSTrackOvalConstants.compactWidth)
                VStack(alignment: .leading, spacing: DSLaneConstants.detailSpacing) {
                    Text(C.previewReadiness).font(.subheadline.weight(.semibold)).foregroundStyle(BrandColors.text)
                    Text(C.previewVerdict).font(.caption).foregroundStyle(BrandColors.dim)
                }
            }
            DSLaneGroup {
                DSLane(title: C.previewWeek, value: C.previewWeekValue)
                DSLane(title: C.previewOnPace) { DSStateBadge(tone: .good, text: C.previewUp) }
            }
            Text(C.sampleButton)
                .font(.subheadline.weight(.bold))
                .foregroundStyle(BrandColors.onAccent)
                .frame(maxWidth: .infinity, minHeight: DSButtonConstants.height)
                .background(BrandColors.accentFill, in: RoundedRectangle(cornerRadius: DSRadius.control, style: .continuous))
            Text(C.previewSend).font(.subheadline.weight(.semibold)).foregroundStyle(BrandColors.accent)
        }
        .padding(DSSpacing.s4)
        .overlay(RoundedRectangle(cornerRadius: DSRadius.card, style: .continuous).stroke(BrandColors.line, style: StrokeStyle(lineWidth: 1, dash: C.previewDash)))
        .accessibilityHidden(true)
    }
}
