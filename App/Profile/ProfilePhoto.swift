import UIKit

enum ProfilePhoto {
    private typealias C = ProfileConstants

    static func squareCrop(_ image: UIImage, maxSide: CGFloat = C.photoSide) -> UIImage? {
        let width = image.size.width * image.scale
        let height = image.size.height * image.scale
        let shortest = min(width, height)
        guard shortest > 0 else { return nil }
        let side = min(maxSide, shortest).rounded(.down)
        let scale = side / shortest
        let drawSize = CGSize(width: width * scale, height: height * scale)
        let origin = CGPoint(x: (side - drawSize.width) / 2, y: (side - drawSize.height) / 2)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        return UIGraphicsImageRenderer(size: CGSize(width: side, height: side), format: format).image { _ in
            image.draw(in: CGRect(origin: origin, size: drawSize))
        }
    }

    static func choices(cameraAvailable: Bool, hasPhoto: Bool) -> [ProfilePhotoChoice] {
        ProfilePhotoChoice.allCases.filter { choice in
            switch choice {
            case .library: true
            case .camera: cameraAvailable
            case .remove: hasPhoto
            }
        }
    }

    static func uploadData(_ image: UIImage) -> Data? {
        guard let square = squareCrop(image) else { return nil }
        for quality in C.jpegQualities {
            if let data = square.jpegData(compressionQuality: quality), data.count <= C.maxUploadBytes { return data }
        }
        return nil
    }
}
