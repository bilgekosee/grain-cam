import CoreImage
import CoreImage.CIFilterBuiltins
import Foundation

/// Applies the current preset to an image. The same code runs on preview
/// frames and on full-resolution photos, so what you see is what you save.
/// `preset` is set from the main thread and read from the render thread.
final class FilterPipeline {
    private let lock = NSLock()
    private var current: FilmPreset

    init(preset: FilmPreset) {
        current = preset
    }

    var preset: FilmPreset {
        get { lock.withLock { current } }
        set { lock.withLock { current = newValue } }
    }

    func apply(to image: CIImage) -> CIImage {
        let preset = self.preset
        let extent = image.extent
        var output = image

        if let lut = preset.lut {
            let cube = CIFilter.colorCubeWithColorSpace()
            cube.inputImage = output
            cube.cubeDimension = Float(lut.size)
            cube.cubeData = lut.data
            cube.colorSpace = CGColorSpace(name: CGColorSpace.sRGB)
            output = cube.outputImage ?? output
        }

        if preset.vignette > 0 {
            let vignette = CIFilter.vignetteEffect()
            vignette.inputImage = output
            vignette.center = CGPoint(x: extent.midX, y: extent.midY)
            vignette.radius = Float(hypot(extent.width, extent.height) * 0.5)
            vignette.intensity = preset.vignette
            vignette.falloff = 0.6
            output = vignette.outputImage ?? output
        }

        if preset.grain > 0 {
            output = addGrain(to: output, amount: preset.grain, extent: extent)
        }

        return output.cropped(to: extent)
    }

    /// Monochrome noise blended with soft light. The noise is moved to a new
    /// random spot each call so it shimmers like film in the live preview,
    /// and it is scaled with the image so a 12 MP photo has the same grain
    /// as the preview.
    private func addGrain(to image: CIImage, amount: Float, extent: CGRect) -> CIImage {
        guard let random = CIFilter.randomGenerator().outputImage else { return image }

        let scale = max(1, extent.width / 1080) * 1.4
        let strength = CGFloat(amount) * 0.55
        let offset = CGAffineTransform(translationX: .random(in: 0...2000), y: .random(in: 0...2000))

        let mono = CIFilter.colorMatrix()
        mono.inputImage = random.transformed(by: offset)
        let fromGreen = CIVector(x: 0, y: strength, z: 0, w: 0)
        mono.rVector = fromGreen
        mono.gVector = fromGreen
        mono.bVector = fromGreen
        mono.aVector = CIVector(x: 0, y: 0, z: 0, w: 0)
        mono.biasVector = CIVector(x: 0.5 - strength / 2, y: 0.5 - strength / 2, z: 0.5 - strength / 2, w: 1)

        guard let noise = mono.outputImage?
            .transformed(by: CGAffineTransform(scaleX: scale, y: scale))
            .transformed(by: CGAffineTransform(translationX: extent.minX, y: extent.minY))
            .cropped(to: extent)
        else { return image }

        let blend = CIFilter.softLightBlendMode()
        blend.inputImage = noise
        blend.backgroundImage = image
        return blend.outputImage ?? image
    }
}
