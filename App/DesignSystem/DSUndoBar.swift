import SwiftUI

struct DSUndoBar: View {
    let item: DSUndoItem
    let onResolve: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var remaining = 1.0

    private typealias C = DSUndoBarConstants

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: C.corner, style: .continuous)
        VStack(spacing: 0) {
            HStack(spacing: DSSpacing.s3) {
                Text(item.text)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(BrandColors.text)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Button(item.undoTitle, action: undo)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(BrandColors.accent)
                    .buttonStyle(.plain)
                    .frame(minWidth: C.minTap, minHeight: C.minTap)
                    .contentShape(Rectangle())
            }
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule().fill(BrandColors.track)
                    Capsule().fill(BrandColors.text).frame(width: proxy.size.width * remaining)
                }
            }
            .frame(height: C.progressHeight)
            .padding(.bottom, C.verticalPadding + DSSpacing.s1)
            .accessibilityHidden(true)
        }
        .padding(.horizontal, C.horizontalPadding)
        .padding(.top, C.verticalPadding / 2)
        .background(BrandColors.card, in: shape)
        .overlay(shape.strokeBorder(BrandColors.cardBorder, lineWidth: 1))
        .padding(.horizontal, C.outerPadding)
        .padding(.bottom, C.bottomPadding)
        .accessibilityElement(children: .contain)
        .task {
            if !reduceMotion {
                withAnimation(.linear(duration: C.seconds)) { remaining = 0 }
            }
            try? await Task.sleep(for: .seconds(C.seconds))
            guard !Task.isCancelled else { return }
            commit()
        }
        .onDisappear { commit(clearing: false) }
    }

    private func undo() {
        if item.undo() { onResolve() }
    }

    private func commit(clearing: Bool = true) {
        if item.commit(), clearing { onResolve() }
    }
}

extension View {
    func dsUndoBar(_ item: Binding<DSUndoItem?>) -> some View {
        overlay(alignment: .bottom) {
            if let value = item.wrappedValue {
                DSUndoBar(item: value) { if item.wrappedValue == value { item.wrappedValue = nil } }
                    .id(value.id)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.snappy, value: item.wrappedValue)
    }
}
