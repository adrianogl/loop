import SwiftUI
import UIKit

enum BrandLogo {
    static func image(for service: BrandService) -> UIImage? {
        guard let name = BrandLogoConstants.files[service],
              let path = Bundle.main.path(forResource: name, ofType: BrandLogoConstants.fileExtension, inDirectory: BrandLogoConstants.directory)
        else { return nil }
        return UIImage(contentsOfFile: path)
    }
}

struct BrandLogoView: View {
    let service: BrandService
    var size: CGFloat = AppConstants.moreIconSize

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: size * BrandLogoConstants.cornerRatio, style: .continuous)
        Group {
            if let logo = BrandLogo.image(for: service) {
                Image(uiImage: logo)
                    .resizable()
                    .scaledToFill()
            } else {
                Image(systemName: service.systemImage)
                    .font(.system(size: size * BrandLogoConstants.symbolRatio, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(service.tint)
            }
        }
        .frame(width: size, height: size)
        .clipShape(shape)
        .accessibilityHidden(true)
    }
}
