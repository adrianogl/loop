import SwiftUI

struct WrittenSectionsView: View {
    let sections: [WrittenSection]
    var showsMark = true

    private typealias C = WrittenViewConstants

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.sectionTop) {
            ForEach(sections, id: \.section.kind) { WrittenSectionView(item: $0) }
            if showsMark { WrittenMarkLabel(sources: sections.flatMap(\.sources)) }
        }
        .frame(maxWidth: C.textMaxWidth, alignment: .leading)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct WrittenSectionView: View {
    let item: WrittenSection

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s2) {
            DSSectionTitle(NarrativeDraftConstants.sectionTitles[item.section.kind] ?? "")
            WrittenSectionText(item: item)
        }
    }
}

struct WrittenSectionText: View {
    let item: WrittenSection

    private typealias C = WrittenViewConstants

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s2) {
            ForEach(Array((item.section.paragraphs + item.notes).enumerated()), id: \.offset) { _, note in paragraph(Text(note.unbrokenPace)) }
            ForEach(Array((item.section.steps + item.steps).enumerated()), id: \.offset) { index, step in
                HStack(alignment: .firstTextBaseline, spacing: DSSpacing.s2) {
                    Text(String(format: C.stepFormat, index + 1)).foregroundStyle(BrandColors.dim).monospacedDigit()
                    paragraph(Text("\(Text(step.title.unbrokenPace).fontWeight(.semibold))\n\(step.text.unbrokenPace)"))
                }
                .font(.callout)
            }
        }
    }

    private func paragraph(_ text: Text) -> some View {
        text.font(.callout).foregroundStyle(BrandColors.text).fixedSize(horizontal: false, vertical: true)
    }
}

struct WrittenPartsView: View {
    let parts: [WrittenPart]

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s3) {
            ForEach(Array(parts.enumerated()), id: \.offset) { _, item in
                VStack(alignment: .leading, spacing: 0) {
                    if !item.part.title.isEmpty {
                        Text(item.part.title.unbrokenPace).font(.subheadline.weight(.semibold)).foregroundStyle(BrandColors.text)
                    }
                    Text(item.part.text.unbrokenPace).font(.callout).foregroundStyle(BrandColors.text).fixedSize(horizontal: false, vertical: true)
                }
                .accessibilityElement(children: .combine)
            }
        }
        .frame(maxWidth: WrittenViewConstants.textMaxWidth, alignment: .leading)
    }
}
