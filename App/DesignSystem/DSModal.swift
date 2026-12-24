import SwiftUI

struct DSModalStack<Content: View>: View {
    @Environment(\.dsModalDepth) private var depth
    @ViewBuilder let content: () -> Content

    var body: some View {
        if depth == .step {
            content()
        } else {
            NavigationStack(root: content)
        }
    }
}

struct DSModalModifier<Modal: View>: ViewModifier {
    @Environment(\.dsModalDepth) private var depth
    @Binding var isPresented: Bool
    let style: DSModalStyle
    let onDismiss: () -> Void
    @ViewBuilder let modal: () -> Modal

    func body(content: Content) -> some View {
        switch (depth, style) {
        case (.none, .sheet):
            content.sheet(isPresented: $isPresented, onDismiss: onDismiss) { root }
        case (.none, .cover):
            content.fullScreenCover(isPresented: $isPresented, onDismiss: onDismiss) { root }
        default:
            content
                .navigationDestination(isPresented: $isPresented) { modal().environment(\.dsModalDepth, .step) }
                .onChange(of: isPresented) { _, shown in
                    if !shown { onDismiss() }
                }
        }
    }

    private var root: some View {
        modal()
            .environment(\.dsModalDepth, .root)
            .environment(\.dsCloseModal) { isPresented = false }
    }
}

struct DSItemModalModifier<Item: Identifiable, Modal: View>: ViewModifier {
    @Binding var item: Item?
    let style: DSModalStyle
    let onDismiss: () -> Void
    @ViewBuilder let modal: (Item) -> Modal
    @State private var last: Item?

    func body(content: Content) -> some View {
        content
            .onChange(of: item?.id, initial: true) { _, _ in
                if let item { last = item }
            }
            .dsModal(isPresented: Binding(get: { item != nil }, set: { if !$0 { item = nil } }), style: style, onDismiss: onDismiss) {
                if let shown = item ?? last { modal(shown).id(shown.id) }
            }
    }
}

struct DSModalCancelModifier: ViewModifier {
    @Environment(\.dsModalDepth) private var depth
    @Environment(\.dismiss) private var dismiss
    let title: String

    func body(content: Content) -> some View {
        if depth == .step {
            content
        } else {
            content.toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(title) { dismiss() } }
            }
        }
    }
}

struct DSModalDetentsModifier: ViewModifier {
    @Environment(\.dsModalDepth) private var depth
    let detents: Set<PresentationDetent>

    func body(content: Content) -> some View {
        if depth == .step {
            content
        } else {
            content.presentationDetents(detents)
        }
    }
}

extension View {
    func dsModal<Modal: View>(
        isPresented: Binding<Bool>, style: DSModalStyle = .sheet, onDismiss: @escaping () -> Void = {}, @ViewBuilder content: @escaping () -> Modal
    ) -> some View {
        modifier(DSModalModifier(isPresented: isPresented, style: style, onDismiss: onDismiss, modal: content))
    }

    func dsModal<Item: Identifiable, Modal: View>(
        item: Binding<Item?>, style: DSModalStyle = .sheet, onDismiss: @escaping () -> Void = {}, @ViewBuilder content: @escaping (Item) -> Modal
    ) -> some View {
        modifier(DSItemModalModifier(item: item, style: style, onDismiss: onDismiss, modal: content))
    }

    func dsModalCancel(_ title: String) -> some View {
        modifier(DSModalCancelModifier(title: title))
    }

    func dsModalDetents(_ detents: Set<PresentationDetent>) -> some View {
        modifier(DSModalDetentsModifier(detents: detents))
    }
}
