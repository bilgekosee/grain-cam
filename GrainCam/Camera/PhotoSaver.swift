import CoreImage
import Photos

enum PhotoSaver {
    enum SaveError: LocalizedError {
        case encodingFailed, notAllowed

        var errorDescription: String? {
            switch self {
            case .encodingFailed: "Fotoğraf hazırlanamadı."
            case .notAllowed: "Fotoğraflar'a kaydetme izni yok. Ayarlar'dan açabilirsin."
            }
        }
    }

    /// Renders the image as a high-quality JPEG in Display P3 and adds it to the photo library.
    static func save(_ image: CIImage, context: CIContext) async throws {
        let colorSpace = CGColorSpace(name: CGColorSpace.displayP3)!
        guard let data = context.jpegRepresentation(
            of: image,
            colorSpace: colorSpace,
            options: [kCGImageDestinationLossyCompressionQuality as CIImageRepresentationOption: 0.92])
        else { throw SaveError.encodingFailed }

        let status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
        guard status == .authorized || status == .limited else { throw SaveError.notAllowed }

        try await PHPhotoLibrary.shared().performChanges {
            PHAssetCreationRequest.forAsset().addResource(with: .photo, data: data, options: nil)
        }
    }
}
