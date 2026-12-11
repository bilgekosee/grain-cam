import CoreImage
import Foundation
import simd

/// A 3D colour lookup table, in the layout `CIColorCubeWithColorSpace` wants:
/// RGBA floats, red changing fastest, then green, then blue.
struct CubeLUT {
    let size: Int
    let data: Data

    /// Builds a LUT by running every grid colour through `transform`.
    /// Input and output are sRGB-encoded values in 0...1.
    static func generate(size: Int = 33, _ transform: (SIMD3<Float>) -> SIMD3<Float>) -> CubeLUT {
        var values = [Float]()
        values.reserveCapacity(size * size * size * 4)
        let step = 1 / Float(size - 1)
        for b in 0..<size {
            for g in 0..<size {
                for r in 0..<size {
                    let input = SIMD3(Float(r) * step, Float(g) * step, Float(b) * step)
                    let out = simd_clamp(transform(input), .zero, .one)
                    values += [out.x, out.y, out.z, 1]
                }
            }
        }
        return CubeLUT(size: size, data: values.withUnsafeBufferPointer { Data(buffer: $0) })
    }

    /// Parses an Adobe/Resolve `.cube` file (3D LUTs only), the format
    /// Lightroom, Photoshop and most LUT packs export.
    static func parse(cube text: String) -> CubeLUT? {
        var size = 0
        var values = [Float]()
        for rawLine in text.split(whereSeparator: \.isNewline) {
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            if line.isEmpty || line.hasPrefix("#") { continue }
            if line.hasPrefix("LUT_3D_SIZE") {
                size = Int(line.split(whereSeparator: \.isWhitespace).last ?? "") ?? 0
                values.reserveCapacity(size * size * size * 4)
                continue
            }
            if line.first?.isLetter == true { continue } // TITLE, DOMAIN_MIN, ...
            let parts = line.split(whereSeparator: \.isWhitespace).compactMap { Float($0) }
            guard parts.count == 3 else { continue }
            values += [parts[0], parts[1], parts[2], 1]
        }
        guard size > 1, values.count == size * size * size * 4 else { return nil }
        return CubeLUT(size: size, data: values.withUnsafeBufferPointer { Data(buffer: $0) })
    }

    /// Loads `name.cube` from the app bundle.
    static func load(named name: String) -> CubeLUT? {
        guard
            let url = Bundle.main.url(forResource: name, withExtension: "cube"),
            let text = try? String(contentsOf: url, encoding: .utf8)
        else { return nil }
        return parse(cube: text)
    }
}
