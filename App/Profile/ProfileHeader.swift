import PhotosUI
import SwiftUI

struct ProfileHeader: View {
    @Environment(AppModel.self) private var model
    @State private var choosing = false
    @State private var showsLibrary = false
    @State private var action: ProfilePhotoAction?
    @State private var item: PhotosPickerItem?
    @State private var picked: ProfilePhotoChoice?

    private typealias C = ProfileConstants
    private var photo: ProfilePhotoModel { model.profilePhoto }

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s2) {
            HStack(spacing: DSSpacing.s4) {
                Button { choosing = true } label: {
                    ProfileAvatar(image: photo.image, name: model.account.user?.name, size: C.largeSize, attention: model.moreNeedsAttention)
                        .overlay(alignment: .bottomTrailing) { cameraBadge }
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(ProfileText.changePhoto)
                Text(model.account.user?.name ?? MoreText.account)
                    .font(BrandFonts.display(C.nameFont))
                    .foregroundStyle(BrandColors.text)
                    .lineLimit(2)
                    .minimumScaleFactor(C.nameScale)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityAddTraits(.isHeader)
            }
            if let error = photo.errorMessage {
                DSStatusLine(tone: .attention, text: error)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.top, C.headerTop)
        .dsModal(isPresented: $choosing, onDismiss: runPicked) {
            ProfilePhotoSheet(choices: choices) { choice in
                picked = choice
                choosing = false
            }
        }
        .photosPicker(isPresented: $showsLibrary, selection: $item, matching: .images)
        .onChange(of: item) { _, value in
            guard let value else { return }
            item = nil
            Task {
                guard let data = try? await value.loadTransferable(type: Data.self), let image = UIImage(data: data) else { return }
                await photo.choose(image)
            }
        }
        .dsModal(item: $action, style: .cover) { _ in
            CameraPicker { image in Task { await photo.choose(image) } }
                .ignoresSafeArea()
        }
    }

    private var cameraBadge: some View {
        Image(systemName: C.cameraSymbol)
            .font(.system(size: C.cameraSymbolSize, weight: .bold))
            .foregroundStyle(BrandColors.onAccent)
            .frame(width: C.cameraSize, height: C.cameraSize)
            .background(BrandColors.accentFill, in: Circle())
            .overlay(Circle().stroke(BrandColors.background, lineWidth: C.cameraBorder))
            .offset(x: C.cameraOffset, y: C.cameraOffset)
    }

    private var choices: [ProfilePhotoChoice] {
        ProfilePhoto.choices(cameraAvailable: CameraPicker.isAvailable, hasPhoto: photo.hasPhoto)
    }

    private func runPicked() {
        guard let choice = picked else { return }
        picked = nil
        switch choice {
        case .library: showsLibrary = true
        case .camera: action = .camera
        case .remove: Task { await photo.remove() }
        }
    }
}
