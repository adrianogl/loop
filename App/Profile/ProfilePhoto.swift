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

    static func tabIcon(photo: UIImage?, initials: String, attention: Bool, traits: UITraitCollection) -> UIImage {
        let size = CGSize(width: C.tabSize, height: C.tabSize)
        let rect = CGRect(origin: .zero, size: size)
        let image = UIGraphicsImageRenderer(size: size).image { _ in
            UIBezierPath(ovalIn: rect).addClip()
            if let photo {
                photo.draw(in: rect)
            } else {
                UIColor(BrandColors.avatar).resolvedColor(with: traits).setFill()
                UIRectFill(rect)
                let font = UIFont.systemFont(ofSize: C.tabSize * C.initialsRatio, weight: .heavy, width: .expanded)
                let text = NSAttributedString(string: initials, attributes: [.font: font, .foregroundColor: UIColor(BrandColors.text).resolvedColor(with: traits)])
                let textSize = text.size()
                text.draw(at: CGPoint(x: (size.width - textSize.width) / 2, y: (size.height - textSize.height) / 2))
            }
            guard attention else { return }
            UIGraphicsGetCurrentContext()?.resetClip()
            let dot = CGRect(x: size.width - C.tabDot, y: 0, width: C.tabDot, height: C.tabDot)
            UIColor(BrandColors.attention).resolvedColor(with: traits).setFill()
            UIBezierPath(ovalIn: dot).fill()
        }
        return image.withRenderingMode(.alwaysOriginal)
    }
}
