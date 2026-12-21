enum ProfilePhotoPending: String {
    case upload
    case delete
}

enum ProfilePhotoAction: Identifiable {
    case camera

    var id: String { "camera" }
}

enum ProfilePhotoChoice: CaseIterable, Identifiable {
    case library
    case camera
    case remove

    var id: Self { self }

    var title: String {
        switch self {
        case .library: ProfileText.chooseFromLibrary
        case .camera: ProfileText.takePhoto
        case .remove: ProfileText.removePhoto
        }
    }
}
