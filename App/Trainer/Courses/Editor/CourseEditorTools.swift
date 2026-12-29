import SwiftUI

struct CourseEditorTile: ViewModifier {
    var fill = BrandColors.card

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: DSRadius.medium, style: .continuous)
        content
            .padding(.horizontal, DSSpacing.s4)
            .padding(.vertical, DSSpacing.s2)
            .frame(minHeight: CourseEditorConstants.toolHeight)
            .background(fill, in: shape)
            .overlay(shape.strokeBorder(BrandColors.cardBorder, lineWidth: 1))
            .contentShape(shape)
    }
}

struct CourseEditorToolStyle: ButtonStyle {
    var tone = CourseEditorToolTone.plain
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(foreground)
            .opacity(isEnabled ? (configuration.isPressed ? DSButtonConstants.pressedOpacity : 1) : DSButtonConstants.disabledOpacity)
            .frame(maxWidth: .infinity, alignment: .leading)
            .modifier(CourseEditorTile(fill: fill))
    }

    private var foreground: Color {
        switch tone {
        case .plain: BrandColors.text
        case .active: BrandColors.onAccent
        case .chosen: BrandColors.background
        }
    }

    private var fill: Color {
        switch tone {
        case .plain: BrandColors.card
        case .active: BrandColors.accentFill
        case .chosen: BrandColors.text
        }
    }
}

struct CourseEditorTools<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s2) { content }
            .fixedSize()
            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
            .padding(CourseEditorConstants.overlayPadding)
    }
}
