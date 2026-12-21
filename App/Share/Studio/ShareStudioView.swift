import PhotosUI
import SwiftUI
import UniformTypeIdentifiers
import WorkoutAnalysis

struct ShareStudioView: View {
    let source: ShareSource
    @Environment(\.dismiss) private var dismiss
    @AppStorage(ShareStudioConstants.formatDefaultsKey) private var format: ShareFormat = .animatedRoute
    @AppStorage(ShareStudioConstants.aspectDefaultsKey) private var aspect: ShareAspect = .story
    @AppStorage(ShareStudioConstants.coloringDefaultsKey) private var coloring: RouteColoring = .pace
    @AppStorage(ShareStudioConstants.hidesEndsDefaultsKey) private var hidesEnds = true
    @AppStorage(ShareStudioConstants.zonePaletteDefaultsKey) private var zonePalette: ShareZonePalette = .colors
    @AppStorage(ShareConstants.fieldsDefaultsKey) private var fieldsText = ShareField.encode(ShareField.defaultEnabled)
    @AppStorage(ShareConstants.recordHiddenDefaultsKey) private var recordHidden = false
    @State private var photoItem: PhotosPickerItem?
    @State private var photo: UIImage?
    @State private var staticPreview: UIImage?
    @State private var exporting = false
    @State private var exported: ExportedFile?
    @State private var message: String?
    @State private var failed = false

    private typealias C = ShareStudioConstants

    private var formats: [ShareFormat] {
        ShareFormat.allCases.filter { format in
            switch format {
            case .animatedRoute, .animatedSquare, .photo: source.track.count >= 2
            case .series: source.series.count >= C.minimumSeriesBars
            case .evolution: source.evolution.count >= C.minimumEvolutionPoints
            case .record: !source.recordHits.isEmpty
            case .sticker, .card, .blocks, .strip: true
            }
        }
    }

    private var current: ShareFormat { formats.contains(format) ? format : formats.first ?? .card }

    private var colorings: [RouteColoring] {
        RouteColoring.allCases.filter { $0 != .zone || !source.zoneFloors.isEmpty }
    }

    private var settings: ShareSettings {
        let usedColoring = colorings.contains(coloring) ? coloring : .pace
        return ShareSettings(format: current, aspect: aspect, coloring: usedColoring, hidesEnds: hidesEnds, fields: enabledFields, zonePalette: zonePalette)
    }

    private var showsZonePalette: Bool {
        (usesColoring && settings.coloring == .zone) || (current == .series && source.series.contains { $0.zone != nil })
    }

    private var enabledFields: Set<ShareField> {
        var fields = ShareField.decode(fieldsText)
        if recordHidden { fields.remove(.record) } else { fields.insert(.record) }
        return fields
    }

    private var isAnimated: Bool { [.animatedRoute, .animatedSquare, .photo].contains(current) }
    private var usesAspect: Bool { [.animatedRoute, .animatedSquare, .photo, .series, .evolution, .record].contains(current) }
    private var usesColoring: Bool { [.animatedRoute, .animatedSquare].contains(current) }
    private var showsRoute: Bool { source.track.count >= 2 && ![.series, .evolution, .record, .blocks].contains(current) }
    private var usesFields: Bool { ![.series, .evolution, .record].contains(current) }
    private var isSticker: Bool { [.sticker, .strip].contains(current) }
    private var acceptsPhoto: Bool { ![.sticker, .strip, .blocks].contains(current) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: DSSpacing.s4) {
                    formatPicker
                    preview.frame(maxWidth: .infinity)
                    if usesAspect {
                        DSSegmentBar(
                            options: ShareAspect.allCases.map { DSSegmentOption(value: $0, title: C.aspectTitles[$0] ?? "") },
                            selection: $aspect,
                            neutral: true
                        )
                        .accessibilityLabel(C.aspectLabel)
                    }
                    options
                    actions
                    if let message {
                        Text(failed ? C.failedMark + message : message)
                            .font(.footnote)
                            .foregroundStyle(failed ? BrandColors.danger : BrandColors.dim)
                    }
                }
                .padding(.horizontal, BrandConstants.screenPadding)
                .padding(.bottom, 32)
            }
            .background(BrandBackground())
            .navigationTitle(ShareConstants.previewTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(C.done) { dismiss() }.tint(BrandColors.accent)
                }
            }
        }
        .task(id: "\(current.rawValue)|\(aspect.rawValue)|\(zonePalette.rawValue)|\(hidesEnds)|\(fieldsText)|\(recordHidden)|\(photo?.hash ?? 0)") {
            staticPreview = isAnimated ? nil : ShareMediaExporter.image(source: source, settings: settings, photo: photo, scale: 2)
            #if DEBUG
            ShareDebugExport.runIfRequested(input: source.input, enabled: settings.fields)
            #endif
        }
        .onChange(of: photoItem) { _, item in
            Task {
                guard let data = try? await item?.loadTransferable(type: Data.self) else { return }
                photo = UIImage(data: data)
            }
        }
        .sheet(item: $exported) { file in
            ActivitySheet(items: [file.url]).presentationDetents([.medium, .large])
        }
    }

    private var formatPicker: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(formats) { item in
                    Button {
                        format = item
                        message = nil
                        failed = false
                    } label: {
                        Text(C.formatTitles[item] ?? item.rawValue)
                            .font(.subheadline.weight(.semibold))
                            .padding(.horizontal, DSSpacing.s3)
                            .frame(minHeight: C.chipHeight)
                            .foregroundStyle(item == current ? BrandColors.onAccent : BrandColors.dim)
                            .background(item == current ? BrandColors.accentFill : Color.clear, in: Capsule())
                            .overlay(Capsule().strokeBorder(BrandColors.line, lineWidth: item == current ? 0 : 1))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.vertical, 4)
        }
    }

    @ViewBuilder
    private var preview: some View {
        let size = ShareStudioCard.size(settings)
        let width = previewWidth
        Group {
            if isAnimated {
                TimelineView(.animation) { timeline in
                    ShareStudioCard(source: source, settings: settings, progress: loopProgress(timeline.date), photo: photo)
                        .scaleEffect(width / size.width, anchor: .topLeading)
                        .frame(width: width, height: size.height * width / size.width, alignment: .topLeading)
                }
            } else if let staticPreview {
                Image(uiImage: staticPreview).resizable().scaledToFit().frame(width: width)
                    .background { if isSticker { CheckerboardView() } }
            } else {
                BrandLoader(size: .regular)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: ShareConstants.previewCornerRadius, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: ShareConstants.previewCornerRadius, style: .continuous).strokeBorder(BrandColors.line, lineWidth: 1))
        .accessibilityLabel(C.formatTitles[current] ?? "")
    }

    private var previewWidth: CGFloat {
        switch current {
        case .card, .sticker: ShareConstants.previewStoryWidth
        case .blocks: ShareConstants.previewBlocksWidth
        case .strip: ShareConstants.previewStripWidth
        default: C.previewWidths[aspect] ?? ShareConstants.previewStoryWidth
        }
    }

    private func loopProgress(_ date: Date) -> Double {
        let cycle = C.animationSeconds + C.holdSeconds
        let elapsed = date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: cycle)
        let linear = min(elapsed / C.animationSeconds, 1)
        return 1 - pow(1 - linear, 2)
    }

    private var actions: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s2) {
            if exporting {
                HStack(spacing: DSSpacing.s2) {
                    BrandLoader(size: .mini)
                    Text(C.generating).foregroundStyle(BrandColors.dim)
                }
                .frame(maxWidth: .infinity)
            }
            if isAnimated {
                primary(C.shareVideo) { try await ShareMediaExporter.video(source: source, settings: settings, photo: photo) }
                secondary(C.shareGif) { try await ShareMediaExporter.gif(source: source, settings: settings, photo: photo) }
                secondary(C.shareImage) { try ShareMediaExporter.imageFile(source: source, settings: settings, photo: photo) }
            } else if isSticker {
                Button(C.copySticker) { copySticker() }
                    .buttonStyle(.ds(.primary))
                secondary(C.shareImage) { try ShareMediaExporter.imageFile(source: source, settings: settings, photo: photo) }
            } else {
                primary(C.shareImage) { try ShareMediaExporter.imageFile(source: source, settings: settings, photo: photo) }
            }
        }
        .disabled(exporting)
    }

    private func primary(_ title: String, make: @escaping () async throws -> URL) -> some View {
        Button(title) { export(make) }
            .buttonStyle(.ds(.primary))
    }

    private func secondary(_ title: String, make: @escaping () async throws -> URL) -> some View {
        Button { export(make) } label: { DSLaneLink(title: title) }
            .buttonStyle(.cardLink)
    }

    private func export(_ make: @escaping () async throws -> URL) {
        exporting = true
        message = nil
        failed = false
        Task {
            do {
                exported = ExportedFile(url: try await make())
            } catch {
                message = C.exportFailed
                failed = true
            }
            exporting = false
        }
    }

    private func copySticker() {
        guard let data = ShareMediaExporter.image(source: source, settings: settings, photo: photo)?.pngData() else { return }
        UIPasteboard.general.setData(data, forPasteboardType: UTType.png.identifier)
        message = C.copiedSticker
        failed = false
    }

    private var options: some View {
        DSLaneGroup {
            if usesColoring {
                DSLane(title: C.coloringLabel) {
                    Picker(C.coloringLabel, selection: $coloring) {
                        ForEach(colorings, id: \.self) { Text(C.coloringTitles[$0] ?? "").tag($0) }
                    }
                    .pickerStyle(.menu)
                    .tint(BrandColors.text)
                }
            }
            if showsZonePalette {
                DSLane(title: C.zonePaletteLabel) {
                    DSSegmentBar(options: C.zonePaletteOptions, selection: $zonePalette, neutral: true)
                        .frame(width: C.zonePaletteWidth)
                }
            }
            if acceptsPhoto {
                DSLane(title: C.backgroundLabel) {
                    HStack(spacing: DSSpacing.s4) {
                        if photo != nil {
                            Button(C.removePhoto) {
                                photo = nil
                                photoItem = nil
                            }
                            .foregroundStyle(BrandColors.dim)
                        }
                        PhotosPicker(selection: $photoItem, matching: .images) {
                            Text(photo == nil ? C.choosePhoto : C.changePhoto)
                        }
                        .foregroundStyle(BrandColors.accent)
                    }
                    .font(.subheadline.weight(.semibold))
                    .frame(minHeight: C.chipHeight)
                }
            }
            if showsRoute {
                DSLaneToggle(title: C.hidesEndsLabel, detail: C.hidesEndsFooter, isOn: $hidesEnds)
            }
            if usesFields {
                ForEach(availableShareFields(source.input), id: \.self) { field in
                    DSLaneToggle(title: ShareConstants.fieldTitles[field] ?? field.rawValue, isOn: fieldBinding(field))
                }
            }
        }
    }

    private func fieldBinding(_ field: ShareField) -> Binding<Bool> {
        Binding(
            get: { enabledFields.contains(field) },
            set: { isOn in
                if field == .record {
                    recordHidden = !isOn
                    return
                }
                var updated = enabledFields
                if isOn { updated.insert(field) } else { updated.remove(field) }
                fieldsText = ShareField.encode(updated)
            }
        )
    }
}

struct ExportedFile: Identifiable {
    let url: URL
    var id: String { url.absoluteString }
}

struct ActivitySheet: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}
