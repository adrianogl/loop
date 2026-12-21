import SwiftUI

struct CoursePickerView: View {
    @Environment(\.dismiss) private var dismiss
    let title: String
    let courses: [SavedCourse]
    let selected: String?
    var showsDefault = false
    var isDefault = false
    var subtitle: String?
    var footnote: String?
    let onPick: (CoursePickerChoice) -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DSSpacing.s3) {
                if let subtitle {
                    Text(subtitle).font(.headline).foregroundStyle(BrandColors.text)
                }
                DSLaneGroup {
                    option(CourseText.noneOption, detail: nil, checked: !isDefault && selected == nil, choice: .none)
                    if showsDefault { option(CourseText.defaultOption, detail: CourseText.defaultDetail, checked: isDefault, choice: .standard) }
                    ForEach(courses) { course in
                        option(course.name, detail: CourseText.summary(course), checked: !isDefault && selected == course.id, choice: .course(course.id))
                    }
                }
                if let footnote {
                    Text(footnote).font(.footnote).foregroundStyle(BrandColors.dim)
                }
            }
            .padding(.horizontal, BrandConstants.screenPadding)
            .padding(.top, DSSpacing.s2)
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
            DSLane(title: name, detail: detail) {
                if checked {
                    Text(CourseText.checkedMark).font(.subheadline.weight(.bold)).foregroundStyle(BrandColors.text)
                }
            }
        }
        .buttonStyle(.cardLink)
        .accessibilityAddTraits(checked ? .isSelected : [])
    }
}
