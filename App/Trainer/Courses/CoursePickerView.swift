import SwiftUI

struct CoursePickerView: View {
    @Environment(\.dismiss) private var dismiss
    let title: String
    let courses: [SavedCourse]
    let selected: String?
    var bound: CoursePickerGroup?
    var subtitle: String?
    var footnote: String?
    let onPick: (CoursePickerChoice) -> Void

    var body: some View {
        let groups = CoursePicker.groups(courses: courses, bound: bound)
        ScrollView {
            VStack(alignment: .leading, spacing: DSSpacing.s3) {
                if let subtitle {
                    Text(subtitle).font(.headline).foregroundStyle(BrandColors.text)
                }
                ForEach(groups) { group in
                    DSLaneGroup(title: group.title.isEmpty ? nil : group.title, first: group.id == groups.first?.id) {
                        ForEach(group.courses) { course in
                            option(course.name, detail: CoursePicker.detail(course, in: group), checked: selected == course.id, choice: .course(course.id))
                        }
                        if group.id == groups.last?.id { noneOption }
                    }
                }
                if groups.isEmpty { DSLaneGroup { noneOption } }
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

    private var noneOption: some View {
        option(CourseText.noneOption, detail: nil, checked: selected == nil, choice: .none)
    }

    private func option(_ name: String, detail: String?, checked: Bool, choice: CoursePickerChoice) -> some View {
        DSLaneCheck(title: name, detail: detail, checked: checked) {
            onPick(choice)
            dismiss()
        }
    }
}
