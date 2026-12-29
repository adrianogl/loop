import SwiftUI

struct CourseEditorFrame<Map: View, Panel: View>: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    var isTyping = false
    @ViewBuilder let map: Map
    @ViewBuilder let panel: Panel
    @State private var size = CGSize.zero

    var body: some View {
        let layout = CourseEditorLayout(size: size, isAccessibilitySize: typeSize.isAccessibilitySize)
        let stack = layout.isWide
            ? AnyLayout(HStackLayout(alignment: .top, spacing: CourseEditorConstants.columnSpacing))
            : AnyLayout(VStackLayout(alignment: .leading, spacing: DSSpacing.s4))
        ScrollView {
            stack {
                if size != .zero {
                    map.frame(height: layout.mapHeight)
                    panel.frame(maxWidth: layout.isWide ? layout.panelWidth : .infinity)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.horizontal, BrandConstants.screenPadding)
            .padding(.top, DSSpacing.s2)
            .padding(.bottom, DSSpacing.s6)
        }
        .onGeometryChange(for: CGSize.self) { $0.size } action: { new in
            if !isTyping || new.width != size.width { size = new }
        }
        .background(BrandBackground())
    }
}
