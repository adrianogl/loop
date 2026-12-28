import SwiftUI

struct DSTwoColumns<Leading: View, Trailing: View>: View {
    var minimumWidth = DSTwoColumnsConstants.minimumWidth
    @ViewBuilder var leading: Leading
    @ViewBuilder var trailing: Trailing
    @State private var width: CGFloat = 0

    private typealias C = DSTwoColumnsConstants

    var body: some View {
        let layout = width >= minimumWidth
            ? AnyLayout(HStackLayout(alignment: .top, spacing: C.columnSpacing))
            : AnyLayout(VStackLayout(alignment: .leading, spacing: C.rowSpacing))
        layout {
            VStack(alignment: .leading, spacing: C.rowSpacing) { leading }
                .frame(maxWidth: .infinity, alignment: .topLeading)
            VStack(alignment: .leading, spacing: C.rowSpacing) { trailing }
                .frame(maxWidth: .infinity, alignment: .topLeading)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
    }
}
