import Foundation
import simd

/// One look: a colour LUT plus grain and vignette.
struct FilmPreset: Identifiable {
    let id: String
    let name: String
    let lut: CubeLUT?
    /// 0 = none, 1 = heavy.
    let grain: Float
    /// 0 = none, 1 = heavy.
    let vignette: Float
}

extension FilmPreset {
    /// Built-in looks. To add one from a `.cube` file, drop the file into
    /// GrainCam/Resources/LUTs, run `xcodegen`, then add for example:
    /// `FilmPreset(id: "mine", name: "Mine", lut: .load(named: "mine"), grain: 0.3, vignette: 0.2)`
    static let all: [FilmPreset] = [
        FilmPreset(id: "natural", name: "Natural", lut: nil, grain: 0, vignette: 0),

        FilmPreset(id: "golden", name: "Golden", lut: .generate { c in
            var c = Look.sCurve(c, 0.35)
            c = Look.saturate(c, 0.9)
            c = Look.splitTone(c, shadows: [0.02, 0.0, -0.02], highlights: [0.06, 0.02, -0.07])
            return Look.fade(c, blacks: 0.06, whites: 0.97)
        }, grain: 0.35, vignette: 0.3),

        FilmPreset(id: "teal-night", name: "Teal Night", lut: .generate { c in
            var c = Look.sCurve(c, 0.45)
            c = Look.splitTone(c, shadows: [-0.04, 0.03, 0.07], highlights: [0.07, 0.02, -0.06])
            c = Look.saturate(c, 0.95)
            return Look.fade(c, blacks: 0.03, whites: 1)
        }, grain: 0.25, vignette: 0.45),

        FilmPreset(id: "mono-400", name: "Mono 400", lut: .generate { c in
            // Red-leaning weights, like shooting B&W with a light orange filter.
            let y = simd_dot(c, [0.45, 0.42, 0.13])
            let curved = Look.sCurve(SIMD3(repeating: y), 0.55)
            return Look.fade(curved, blacks: 0.04, whites: 0.98)
        }, grain: 0.6, vignette: 0.35),

        FilmPreset(id: "faded", name: "Faded Memory", lut: .generate { c in
            var c = Look.sCurve(c, -0.15)
            c = Look.saturate(c, 0.72)
            c = Look.splitTone(c, shadows: [-0.01, 0.03, 0.01], highlights: [0.04, 0.03, -0.01])
            return Look.fade(c, blacks: 0.12, whites: 0.93)
        }, grain: 0.4, vignette: 0.2),

        FilmPreset(id: "chrome", name: "Chrome Pop", lut: .generate { c in
            var c = Look.sCurve(c, 0.4)
            c = Look.saturate(c, 1.25)
            c = Look.splitTone(c, shadows: [-0.02, 0.0, 0.04], highlights: [0.02, 0.01, 0.0])
            return c
        }, grain: 0.15, vignette: 0.15),
    ]
}

/// Small colour operations for building LUTs. All work on sRGB values in 0...1.
enum Look {
    static func luma(_ c: SIMD3<Float>) -> Float {
        simd_dot(c, [0.2126, 0.7152, 0.0722])
    }

    /// Positive amount adds contrast, negative flattens.
    static func sCurve(_ c: SIMD3<Float>, _ amount: Float) -> SIMD3<Float> {
        let smooth = c * c * (3 - 2 * c)
        return c + (smooth - c) * amount
    }

    /// 1 = unchanged, 0 = grey, above 1 = more colour.
    static func saturate(_ c: SIMD3<Float>, _ amount: Float) -> SIMD3<Float> {
        let y = SIMD3(repeating: luma(c))
        return y + (c - y) * amount
    }

    /// Adds a colour shift to shadows and another to highlights.
    static func splitTone(_ c: SIMD3<Float>, shadows: SIMD3<Float>, highlights: SIMD3<Float>) -> SIMD3<Float> {
        let y = luma(c)
        let shadowWeight = (1 - y) * (1 - y)
        let highlightWeight = y * y
        return c + shadows * shadowWeight + highlights * highlightWeight
    }

    /// Lifts black and lowers white, the "matte" film look.
    static func fade(_ c: SIMD3<Float>, blacks: Float, whites: Float) -> SIMD3<Float> {
        SIMD3(repeating: blacks) + c * (whites - blacks)
    }
}
