import Insights
import SwiftUI

struct CourseMapPage: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var model: CourseMapModel
    let resolved: ResolvedCourse
    let title: String

    private typealias C = CourseMapPageConstants

    init(resolved: ResolvedCourse, workout: TrainerWorkout) {
        self.resolved = resolved
        title = CourseMapText.title(resolved, workout: workout)
        _model = State(initialValue: CourseMapModel(plan: CourseMapPlan(resolved, workout: workout)))
    }

    var body: some View {
        GeometryReader { proxy in
            let layout = CourseMapPageLayout(
                size: proxy.size, topInset: proxy.safeAreaInsets.top, bottomInset: proxy.safeAreaInsets.bottom, isAccessibilitySize: typeSize.isAccessibilitySize
            )
            let stack = layout.isSideBySide ? AnyLayout(HStackLayout(spacing: 0)) : AnyLayout(VStackLayout(spacing: 0))
            stack {
                CourseMapCanvas(model: model, label: CourseRouteText.mapLabel(resolved))
                    .ignoresSafeArea(edges: layout.isSideBySide ? [.top, .leading, .bottom] : .top)
                    .frame(height: layout.isSideBySide ? nil : layout.mapHeight)
                    .overlay(alignment: .topLeading) { CourseMapHeader(title: title) }
                CourseMapPanel(model: model, resolved: resolved, layout: layout)
                    .frame(width: layout.isSideBySide ? layout.panelWidth : nil)
                    .overlay(alignment: .leading) {
                        if layout.isSideBySide { Rectangle().fill(BrandColors.line).frame(width: 1).ignoresSafeArea() }
                    }
            }
        }
        .background(BrandColors.background.ignoresSafeArea())
    }
}

struct CourseMapHeader: View {
    @Environment(\.dismiss) private var dismiss
    let title: String

    private typealias C = CourseMapPageConstants

    var body: some View {
        HStack(spacing: C.headerSpacing) {
            Button { dismiss() } label: { CourseMapButtonLabel(symbol: C.closeSymbol) }
                .buttonStyle(.plain)
                .accessibilityLabel(CourseMapText.close)
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(BrandColors.text)
                .lineLimit(1)
                .padding(.horizontal, C.titlePadding)
                .frame(minHeight: C.buttonSize)
                .background(BrandColors.card, in: Capsule())
                .accessibilityAddTraits(.isHeader)
        }
        .dynamicTypeSize(...C.largestHeaderType)
        .padding(.horizontal, DSSpacing.s5)
        .padding(.top, DSSpacing.s2)
    }
}

struct CourseMapButtonLabel: View {
    let symbol: String

    private typealias C = CourseMapPageConstants

    var body: some View {
        Image(systemName: symbol)
            .font(.body.weight(.semibold))
            .foregroundStyle(BrandColors.text)
            .frame(width: C.buttonSize, height: C.buttonSize)
            .background(BrandColors.card, in: Circle())
            .shadow(color: .black.opacity(C.shadowOpacity), radius: C.shadowRadius, y: C.shadowOffset)
            .contentShape(Circle())
            .dynamicTypeSize(...DynamicTypeSize.large)
    }
}
