import SwiftUI

private typealias C = ActivityExclusionConstants

struct ActivityDeleteModifier: ViewModifier {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    let activityId: Int64
    @Binding var isPresented: Bool
    @State private var confirmsOwn = false
    @State private var undo: DSUndoItem?
    @State private var failure: String?
    @State private var deleting = false
    @State private var isVisible = true

    func body(content: Content) -> some View {
        content
            .opacity(undo == nil ? 1 : C.pendingOpacity)
            .disabled(deleting || undo != nil)
            .onAppear { isVisible = true }
            .onDisappear { isVisible = false }
            .onChange(of: isPresented) { _, shows in
                guard shows else { return }
                isPresented = false
                start()
            }
            .dsConfirmation(isPresented: $confirmsOwn, content: C.ownConfirmation(subtitle: app.activityDeletionLabel(activityId)), onConfirm: delete)
            .dsUndoBar($undo)
            .overlay(alignment: .bottom) {
                if let failure {
                    ActivityDeleteFailureBar(text: failure) { self.failure = nil }
                }
            }
    }

    private func start() {
        failure = nil
        if app.isOwnActivity(activityId) {
            confirmsOwn = true
        } else {
            undo = DSUndoItem(text: C.undoText, undo: {}, commit: delete)
        }
    }

    private func delete() {
        deleting = true
        Task {
            let result = await app.deleteActivity(activityId)
            deleting = false
            if let result { failure = result } else if isVisible { dismiss() }
        }
    }
}

struct ActivityDeleteFailureBar: View {
    var tone: DSStateTone = .bad
    let text: String
    let close: () -> Void

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: DSUndoBarConstants.corner, style: .continuous)
        Button(action: close) {
            DSStatusLine(tone: tone, text: text)
                .padding(DSUndoBarConstants.horizontalPadding)
                .frame(minHeight: DSUndoBarConstants.minTap)
                .background(BrandColors.card, in: shape)
                .overlay(shape.strokeBorder(BrandColors.cardBorder, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .padding(.horizontal, DSUndoBarConstants.outerPadding)
        .padding(.bottom, DSUndoBarConstants.bottomPadding)
        .task {
            try? await Task.sleep(for: .seconds(C.failureSeconds))
            guard !Task.isCancelled else { return }
            close()
        }
    }
}

struct ActivityDeleteButton: View {
    @Binding var isPresented: Bool

    var body: some View {
        Button(role: .destructive) { isPresented = true } label: {
            Label(C.deleteTitle, systemImage: C.deleteSymbol)
        }
    }
}

extension View {
    func activityDeletion(_ activityId: Int64, isPresented: Binding<Bool>) -> some View {
        modifier(ActivityDeleteModifier(activityId: activityId, isPresented: isPresented))
    }
}
