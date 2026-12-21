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
        VStack(spacing: C.nameSpacing) {
            ProfileAvatar(image: photo.image, name: model.account.user?.name, size: C.largeSize, attention: model.moreNeedsAttention)
            Text(model.account.user?.name ?? MoreText.account)
                .font(BrandFonts.display(C.nameFont))
                .foregroundStyle(BrandColors.text)
                .lineLimit(1)
                .padding(.top, DSSpacing.s2)
            Button(ProfileText.changePhoto) { choosing = true }
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(BrandColors.accent)
                .buttonStyle(.plain)
                .frame(minHeight: DSLaneConstants.minHeight)
            if let error = photo.errorMessage {
                DSStatusLine(tone: .attention, text: error)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.top, C.headerTop)
        .padding(.bottom, C.headerBottom)
        .sheet(isPresented: $choosing, onDismiss: runPicked) {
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
        .fullScreenCover(item: $action) { _ in
            CameraPicker { image in Task { await photo.choose(image) } }
                .ignoresSafeArea()
        }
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
