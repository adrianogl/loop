import SwiftUI

struct RootCornersClearance: ViewModifier {
    let isActive: Bool
    @Environment(\.horizontalSizeClass) private var sizeClass

    private var amount: CGFloat {
        guard sizeClass == .regular, isActive else { return 0 }
        return SidebarConstants.cornerTop + SidebarConstants.cornerHeight
    }

    func body(content: Content) -> some View {
        content
            .padding(.top, amount)
            .background(BrandBackground().ignoresSafeArea())
            .animation(.smooth, value: amount)
    }
}

extension View {
    func rootCornersClearance(_ isActive: Bool = true) -> some View {
        modifier(RootCornersClearance(isActive: isActive))
    }
}
