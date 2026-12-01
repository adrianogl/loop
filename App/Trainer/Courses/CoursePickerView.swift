import SwiftUI

struct CoursePickerView: View {
    @Environment(\.dismiss) private var dismiss
    let title: String
    let courses: [SavedCourse]
    let selected: String?
    var showsDefault = false
    var isDefault = false
    let onPick: (CoursePickerChoice) -> Void

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                if showsDefault { option(CourseText.defaultOption, detail: nil, checked: isDefault, choice: .standard) }
                option(CourseText.noneOption, detail: nil, checked: !isDefault && selected == nil, choice: .none)
                ForEach(courses) { course in
                    option(course.name, detail: CourseText.summary(course), checked: !isDefault && selected == course.id, choice: .course(course.id))
                }
            }
            .brandCard()
            .padding(.horizontal, BrandConstants.screenPadding)
            .padding(.top, 8)
        }
        .background(BrandBackground())
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
    }

    private func option(_ name: String, detail: String?, checked: Bool, choice: CoursePickerChoice) -> some View {
        Button {
            onPick(choice)
            dismiss()
        } label: {
            TrainerPlanRow(title: name, showsDivider: choice != (showsDefault ? .standard : .none)) {
                if let detail { Text(detail).font(.footnote).foregroundStyle(BrandColors.dim).monospacedDigit() }
                if checked { Image(systemName: "checkmark").font(.subheadline.weight(.bold)).foregroundStyle(BrandColors.accent) }
            }
        }
        .buttonStyle(.plain)
    }
}
