import SwiftUI

struct CourseNameLane: View {
    @Binding var name: String

    var body: some View {
        DSLane(title: CourseSaveText.nameLabel) {
            TextField(CourseSaveText.namePlaceholder, text: $name)
                .textInputAutocapitalization(.words)
                .multilineTextAlignment(.trailing)
                .frame(minHeight: CourseSaveConstants.fieldHeight)
                .accessibilityLabel(CourseSaveText.nameLabel)
        }
    }
}

struct CourseBindingLane: View {
    @Binding var binding: CourseWorkoutType?
    let types: [CourseWorkoutType]

    var body: some View {
        DSLane(title: CourseSaveText.bindingLabel) {
            Picker(CourseSaveText.bindingLabel, selection: $binding) {
                Text(CourseText.none).tag(CourseWorkoutType?.none)
                ForEach(types) { Text(CourseText.typeName($0)).tag(Optional($0)) }
            }
            .pickerStyle(.menu)
            .fixedSize()
            .tint(BrandColors.text)
        }
    }
}
