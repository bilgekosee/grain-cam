import CoreImage
import CoreImage.CIFilterBuiltins
import Foundation

/// Applies the current preset to an image. The same code runs on preview
/// frames and on full-resolution photos, so what you see is what you save.
/// `preset` is set from the main thread and read from the render thread.
final class FilterPipeline {
    private let lock = NSLock()
    private var current: FilmPreset
    private var currentGrainScale: Float
    /// The live preview does not wait for a LUT that is still being built
    /// (it shows the frame unfiltered for a moment); a saved photo does.
    private let waitsForLUT: Bool

    init(preset: FilmPreset, grainScale: Float = 1, waitsForLUT: Bool = false) {
        current = preset
        currentGrainScale = grainScale
        self.waitsForLUT = waitsForLUT
        // Build the grain tile now, not on the first frame that needs it:
        // it loops over pixels on the CPU (AGENTS rule 3).
        _ = Self.grainTile
    }

    var preset: FilmPreset {
        get { lock.withLock { current } }
        set { lock.withLock { current = newValue } }
    }

    /// The user's grain setting, multiplying the look's own grain.
    var grainScale: Float {
        get { lock.withLock { currentGrainScale } }
        set { lock.withLock { currentGrainScale = newValue } }
    }

    func apply(to image: CIImage) -> CIImage {
        let (preset, grainScale) = lock.withLock { (current, currentGrainScale) }
        let grain = preset.grain * grainScale
        let extent = image.extent
        var output = image

        let lut = waitsForLUT ? preset.lut?.value : preset.lut?.peek().lut
        if let lut {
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

        if grain > 0 {
            output = addGrain(to: output, amount: grain, extent: extent)
        }

        return output.cropped(to: extent)
    }

    /// Fine monochrome grain blended with soft light. It is a fixed noise
    /// tile, so it stays still in the live preview instead of crawling, and
    /// it is scaled with the image, so a 12 MP photo has the same grain as
    /// the preview.
    private func addGrain(to image: CIImage, amount: Float, extent: CGRect) -> CIImage {
        let scale = max(1, extent.width / 1080)
        // The tile's standard deviation after the blur is about 0.14 around
        // mid grey; stretch it so `amount` 1 gives a strong but not harsh grain.
        let gain = CGFloat(amount) * 0.18 / 0.14

        let levels = CIFilter.colorMatrix()
        levels.inputImage = Self.grainTile
            .transformed(by: CGAffineTransform(scaleX: scale, y: scale))
            .applyingGaussianBlur(sigma: 0.45 * scale)
        levels.rVector = CIVector(x: gain, y: 0, z: 0, w: 0)
        levels.gVector = CIVector(x: 0, y: gain, z: 0, w: 0)
        levels.bVector = CIVector(x: 0, y: 0, z: gain, w: 0)
        levels.aVector = CIVector(x: 0, y: 0, z: 0, w: 0)
        levels.biasVector = CIVector(x: 0.5 - gain / 2, y: 0.5 - gain / 2, z: 0.5 - gain / 2, w: 1)

        guard let noise = levels.outputImage?
            .transformed(by: CGAffineTransform(translationX: extent.minX, y: extent.minY))
            .cropped(to: extent)
        else { return image }

        let blend = CIFilter.softLightBlendMode()
        blend.inputImage = noise
        blend.backgroundImage = image
        return blend.outputImage ?? image
    }

    /// Grey noise with a bell-shaped spread (mean 0.5, deviation 0.25),
    /// tiled without end. Built once on first use. `CIRandomGenerator` is
    /// not used: its values are not limited to 0...1 and make bright specks.
    private static let grainTile: CIImage = {
        let side = 512
        var generator = SplitMix64(seed: 0x6772_6169_6e)
        var bytes = [UInt8](repeating: 255, count: side * side * 4)
        for pixel in 0..<(side * side) {
            // Box-Muller: two uniform numbers to one normally distributed one.
            let u1 = max(Double(generator.next() >> 11) / Double(1 << 53), 1e-12)
            let u2 = Double(generator.next() >> 11) / Double(1 << 53)
            let normal = (-2 * log(u1)).squareRoot() * cos(2 * .pi * u2)
            let value = UInt8(max(0, min(255, (0.5 + normal * 0.25) * 255)))
            bytes[pixel * 4] = value
            bytes[pixel * 4 + 1] = value
            bytes[pixel * 4 + 2] = value
        }
        let tile = CIImage(bitmapData: Data(bytes), bytesPerRow: side * 4,
                           size: CGSize(width: side, height: side), format: .RGBA8, colorSpace: nil)
        let tiler = CIFilter.affineTile()
        tiler.inputImage = tile
        tiler.transform = .identity
        return tiler.outputImage ?? tile
    }()
}

/// Small seeded random generator, so the grain pattern is the same every
/// launch (and in every saved photo).
private struct SplitMix64 {
    private var state: UInt64
    init(seed: UInt64) { state = seed }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}
