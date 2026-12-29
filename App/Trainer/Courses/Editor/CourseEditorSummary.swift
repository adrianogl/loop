import SwiftUI

struct CourseEditorSummary: View {
    let model: CourseEditorModel
    var marks = CourseMarkPositions()
    var showsStrip = true
    @ScaledMetric(relativeTo: .title) private var distanceSize = CourseConstants.distanceSize
    @ScaledMetric(relativeTo: .title) private var climbSize = CourseEditorConstants.climbSize

    var body: some View {
        numbers
        if showsStrip { strip }
    }

    private var numbers: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .lastTextBaseline, spacing: DSSpacing.s4) {
                distance
                Spacer(minLength: 0)
                climb(alignment: .trailing)
            }
            VStack(alignment: .leading, spacing: DSSpacing.s3) {
                distance
                climb(alignment: .leading)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(CourseEditorText.spoken(
            kind: model.kind, measured: model.measuredMeters, nominal: model.nominalMeters, elevation: model.elevation, gain: model.profile?.gain
        ))
    }

    private var distance: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: DSSpacing.tight) {
                Text(CourseEditorText.distance(model.nominalMeters))
                    .font(BrandFonts.number(distanceSize))
                    .foregroundStyle(BrandColors.text)
                Text(CourseEditorText.kilometers).font(.subheadline).foregroundStyle(BrandColors.dim)
            }
            Text(CourseEditorText.detail(kind: model.kind, measured: model.measuredMeters, nominal: model.nominalMeters) ?? " ")
                .font(.footnote)
                .foregroundStyle(BrandColors.dim)
        }
    }

    private func climb(alignment: HorizontalAlignment) -> some View {
        VStack(alignment: alignment, spacing: 0) {
            if let profile = model.profile {
                Text(CourseEditorText.climb(profile.gain))
                    .font(BrandFonts.number(climbSize))
                    .foregroundStyle(BrandColors.text)
            }
            if let note = CourseEditorText.climbNote(model.elevation) {
                Text(note).font(.footnote).foregroundStyle(BrandColors.dim)
            }
        }
    }

    private var strip: some View {
        CourseAltitudeChart(
            profile: model.profile?.points ?? [], total: model.profile?.meters ?? model.measuredMeters, turns: model.profile?.turns ?? [], marks: marks
        )
        .overlay(alignment: .bottom) {
            if model.profile == nil { Rectangle().fill(BrandColors.line).frame(height: 1) }
        }
        .accessibilityHidden(true)
    }
}
