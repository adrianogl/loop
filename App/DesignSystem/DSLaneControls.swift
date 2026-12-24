import SwiftUI

struct DSLaneToggle: View {
    let title: String
    var detail: String?
    @Binding var isOn: Bool

    var body: some View {
        DSLane(title: title, detail: detail) {
            Toggle(title, isOn: $isOn)
                .labelsHidden()
                .tint(BrandColors.accentFill)
                .fixedSize()
                .dsLaneControlAlignment()
        }
    }
}

extension View {
    func dsLaneControlAlignment() -> some View {
        alignmentGuide(.firstTextBaseline) { $0[VerticalAlignment.center] + DSLaneConstants.controlBaselineOffset }
    }
}

struct DSLaneCheck: View {
    let title: String
    var detail: String?
    let checked: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            DSLane(title: title, detail: detail) {
                if checked {
                    Text(DSLaneConstants.checkMark)
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(BrandColors.accent)
                }
            }
            .frame(minHeight: DSLaneConstants.minHeight)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(checked ? [.isButton, .isSelected] : .isButton)
    }
}

struct DSLaneAction: View {
    let title: String
    var detail: String?
    var role: ButtonRole?
    let action: () -> Void

    var body: some View {
        Button(role: role, action: action) {
            DSLane(title: title, detail: detail, tint: role == .destructive ? BrandColors.danger : BrandColors.accent) { EmptyView() }
                .frame(minHeight: DSLaneConstants.minHeight)
        }
        .buttonStyle(.plain)
    }
}

struct DSQuote: View {
    let text: String
    var monospaced = false

    var body: some View {
        Text(text)
            .font(monospaced ? .system(.caption, design: .monospaced) : .footnote)
            .foregroundStyle(BrandColors.text)
            .textSelection(.enabled)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.leading, DSLaneConstants.quoteInset)
            .padding(.vertical, DSLaneConstants.quoteVertical)
            .overlay(alignment: .leading) {
                Rectangle().fill(BrandColors.line).frame(width: DSLaneConstants.quoteRule)
            }
    }
}

struct DSLaneDate: View {
    let title: String
    @Binding var selection: Date
    var range: PartialRangeFrom<Date>?
    var bounds: ClosedRange<Date>?
    var components: DatePickerComponents = .date

    var body: some View {
        DSLane(title: title) {
            picker
                .labelsHidden()
                .tint(BrandColors.accent)
                .fixedSize()
                .dsLaneControlAlignment()
        }
    }

    @ViewBuilder
    private var picker: some View {
        if let bounds {
            DatePicker(title, selection: $selection, in: bounds, displayedComponents: components)
        } else if let range {
            DatePicker(title, selection: $selection, in: range, displayedComponents: components)
        } else {
            DatePicker(title, selection: $selection, displayedComponents: components)
        }
    }
}
