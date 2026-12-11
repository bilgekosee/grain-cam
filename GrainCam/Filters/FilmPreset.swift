import Foundation
import simd

/// One look: a colour LUT plus grain and vignette.
struct FilmPreset: Identifiable {
    let id: String
    let name: String
    /// Built on first use (see `LazyLUT`); nil for a look with no colour change.
    let lut: LazyLUT?
    /// 0 = none, 1 = heavy.
    let grain: Float
    /// 0 = none, 1 = heavy.
    let vignette: Float

    /// `lut` is not evaluated here: it runs the first time the look is used.
    init(id: String, name: String, lut: @autoclosure @escaping () -> CubeLUT?, grain: Float, vignette: Float) {
        self.id = id
        self.name = name
        self.lut = LazyLUT(lut)
        self.grain = grain
        self.vignette = vignette
    }

    /// Builds every look's LUT in the background, current one first.
    static func prepareAll(startingWith first: Int) {
        let order = all.indices.sorted { a, b in (a == first ? 0 : 1, a) < (b == first ? 0 : 1, b) }
        DispatchQueue.global(qos: .utility).async {
            for index in order { _ = all[index].lut?.value }
        }
    }
}

extension FilmPreset {
    /// Built-in looks. To add one from a `.cube` file, drop the file into
    /// GrainCam/Resources/LUTs, run `xcodegen`, then add for example:
    /// `FilmPreset(id: "mine", name: "Mine", lut: .load(named: "mine"), grain: 0.3, vignette: 0.2)`
    static let all: [FilmPreset] = [
        FilmPreset(id: "natural", name: "Natural", lut: nil, grain: 0, vignette: 0),

        // Every look below is built from a slider recipe people share for
        // phone editing apps (see `Recipe`). Base filters are our own
        // approximations; names are ours.

        // Retro diner: cool, slightly teal room, deep shadows, warm skin.
        FilmPreset(id: "diner", name: "Diner", lut: .generate(Recipe(
            base: { Look.splitTone($0, shadows: [-0.02, 0.01, 0.03], highlights: [0.01, 0.005, -0.01]) },
            contrast: 1.3, saturation: 0.8, temperature: -1.6, tint: -0.5,
            shadows: -2.5, skinTone: 2.6, fade: 1
        ).apply), grain: 0.12, vignette: 0.15),

        // Hazy pink dream: darker, soft contrast, rosy cast, faded blacks.
        FilmPreset(id: "pink-haze", name: "Pink Haze", lut: .generate(Recipe(
            base: { Look.splitTone($0, shadows: [0.06, -0.01, 0.06], highlights: [0.07, -0.01, 0.04]) },
            exposure: -3.5, contrast: -2, saturation: 1.5, highlights: 2.5,
            skinTone: -0.5, fade: 1.5
        ).apply), grain: 0, vignette: 0.25),

        // Instant-print look: flat, muted, yellow highlights, green shadows,
        // strong vignette and visible grain.
        FilmPreset(id: "instant", name: "Instant", lut: .generate(Recipe(
            base: { Look.warm($0, 0.02) },
            exposure: -0.8, contrast: -1, saturation: -0.5, highlights: 3.6, shadows: 0.8,
            skinTone: -1.8, fade: 1.6,
            highlightTint: (Recipe.yellow, 7.8), shadowTint: (Recipe.green, 2)
        ).apply), grain: 0.35, vignette: 0.55),

        // Old point-and-shoot: warm-magenta, faded, green-tinted shadows.
        FilmPreset(id: "old-cam", name: "Old Cam", lut: .generate(Recipe(
            base: { Look.sCurve($0, -0.1) },
            exposure: -1, saturation: -1.2, temperature: 1.1, tint: 2.7, highlights: 7.6,
            skinTone: 1.3, fade: 1.7,
            shadowTint: (Recipe.green, 4.9)
        ).apply), grain: 0.2, vignette: 0.2),

        // Popular community recipes (Pinterest, collected by gridfiti.com).
        // Each base look is our own guess at the kind of preset the recipe
        // starts from; the slider values are the recipe's.

        // Warm, soft vintage portrait.
        FilmPreset(id: "vintage", name: "Vintage", lut: .generate(Recipe(
            base: Recipe.base(9, BaseLook.pinkHighlights),
            exposure: -1.1, contrast: -1, temperature: 1.5, tint: 1.9, highlights: 6, skinTone: 1
        ).apply), grain: 0, vignette: 0),

        // Bright flash-on-film: punchy colour, warm, green-tinted shadows.
        FilmPreset(id: "flash", name: "Flash", lut: .generate(Recipe(
            base: Recipe.base(12, BaseLook.pinkHighlights),
            exposure: -2, contrast: 1, saturation: 1, temperature: 3.3, tint: 2, highlights: 7, shadows: 1.5,
            skinTone: 2, fade: 2, shadowTint: (Recipe.green, 4)
        ).apply), grain: 0, vignette: 0),

        // Brown-beige vintage, orange in highlights and shadows.
        FilmPreset(id: "beige", name: "Beige", lut: .generate(Recipe(
            base: Recipe.base(9.3, BaseLook.warmBrown),
            exposure: -3.9, saturation: -1.1, temperature: 3.7, highlights: 2.2,
            highlightTint: (Recipe.orange, 1.1), shadowTint: (Recipe.orange, 3.8)
        ).apply), grain: 0, vignette: 0),

        // Creamy coffee tones, bright and soft.
        FilmPreset(id: "coffee", name: "Coffee", lut: .generate(Recipe(
            base: Recipe.base(12, BaseLook.golden),
            exposure: 1.6, contrast: -1.5, saturation: -2.3, temperature: 2.2, highlights: 5.7, shadows: 1.3
        ).apply), grain: 0, vignette: 0),

        // 90s print: contrasty, muted, faded with blue shadows.
        FilmPreset(id: "nineties", name: "90s", lut: .generate(Recipe(
            base: Recipe.base(12, BaseLook.retroFade),
            exposure: -2, contrast: 4, saturation: -2.5, skinTone: 3.5, fade: 3,
            shadowTint: (Recipe.blue, 4)
        ).apply), grain: 0, vignette: 0),

        // Summer beach: bright, faded, blue shadows, visible grain.
        FilmPreset(id: "beach", name: "Beach", lut: .generate(Recipe(
            base: Recipe.base(7, BaseLook.coolShadows),
            exposure: 1, contrast: -1, saturation: 1, temperature: 0.5, fade: 1.5,
            shadowTint: (Recipe.blue, 4)
        ).apply), grain: Recipe.grain(4), vignette: 0),

        // Moody sunset: darker, flat, mellow warm colour.
        FilmPreset(id: "moody", name: "Moody", lut: .generate(Recipe(
            base: Recipe.base(12, BaseLook.mellow),
            exposure: -4.2, contrast: -3.9, temperature: 0.5
        ).apply), grain: 0, vignette: 0),

        // Warm pastel: soft contrast, airy, a little less colour.
        FilmPreset(id: "pastel", name: "Pastel", lut: .generate(Recipe(
            base: Recipe.base(12, BaseLook.softPastel),
            contrast: -1.7, saturation: -1.4, highlights: 8.2
        ).apply), grain: 0, vignette: 0),

        // Cool purple-pink haze.
        FilmPreset(id: "lilac", name: "Lilac", lut: .generate(Recipe(
            base: Recipe.base(12, BaseLook.pinkHighlights),
            contrast: -1.5, saturation: -2, temperature: -1, tint: 2, highlights: 6, skinTone: -4, fade: 2
        ).apply), grain: Recipe.grain(2.5), vignette: 0),

        // Bronze autumn: warm skin, lifted shadows, rich colour.
        FilmPreset(id: "autumn", name: "Autumn", lut: .generate(Recipe(
            base: Recipe.base(5.9, BaseLook.pinkHighlights),
            exposure: -3.7, contrast: -2.8, saturation: 1.7, temperature: -1.8, tint: 2.6, shadows: 3.2,
            skinTone: 4
        ).apply), grain: Recipe.grain(2.4), vignette: 0),

        // Grainy black and white.
        FilmPreset(id: "noir", name: "Noir", lut: .generate(Recipe(
            base: Recipe.base(12, BaseLook.contrastyMono),
            exposure: -3, contrast: 1, highlights: 6, fade: 3
        ).apply), grain: Recipe.grain(8), vignette: 0),

        // Recipes shared for the iPhone Photos app's edit sliders.

        // Golden-hour flowers: rich colour, cool-magenta cast, soft highlights.
        FilmPreset(id: "bloom", name: "Bloom", lut: .generate(Recipe.photos(
            exposure: -20, brilliance: 10, highlights: -90, shadows: -5, brightness: 20, blackPoint: 15,
            saturation: 35, vibrance: -10, warmth: -50, tint: 65, definition: 30
        ).apply), grain: 0, vignette: 0),

        // Cold winter blues: darker, crisp, held-back highlights.
        FilmPreset(id: "winter", name: "Winter", lut: .generate(Recipe.photos(
            highlights: -60, contrast: 20, brightness: -40, saturation: 30, vibrance: -28, warmth: -60, tint: 4
        ).apply), grain: 0, vignette: 0),

        // Dreamy: soft, glowing, lifted shadows, no harsh highlights.
        FilmPreset(id: "dreamy", name: "Dreamy", lut: .generate(Recipe.photos(
            exposure: -30, brilliance: 75, highlights: -100, shadows: 58, contrast: -13, brightness: 32,
            saturation: 16, vibrance: 10
        ).apply), grain: 0, vignette: 0),

        // Late-afternoon warmth: glowing shadows, soft highlights, rosy tint.
        FilmPreset(id: "golden-hour", name: "Golden Hour", lut: .generate(Recipe.photos(
            exposure: -50, brilliance: 50, highlights: -50, shadows: 40, contrast: -31, brightness: 25, blackPoint: 22,
            saturation: 20, vibrance: 22, warmth: 8, tint: 21
        ).apply), grain: 0, vignette: 0.06),

        // Cozy autumn mood: warm, a little darker, open shadows.
        FilmPreset(id: "cozy", name: "Cozy", lut: .generate(Recipe.photos(
            exposure: -12, brilliance: 15, highlights: -35, shadows: 18, contrast: 12, saturation: 8, warmth: 25
        ).apply), grain: 0, vignette: 0),

        // Soft pink dusk: gentle contrast, warm-pink cast.
        FilmPreset(id: "dusk", name: "Dusk", lut: .generate(Recipe.photos(
            exposure: 4, highlights: -35, shadows: 28, contrast: -15, saturation: 8, warmth: 8, tint: 12
        ).apply), grain: 0, vignette: 0),

        // Cool, moody sea: deeper blacks, held-back highlights.
        FilmPreset(id: "tide", name: "Tide", lut: .generate(Recipe.photos(
            exposure: -12, brilliance: 10, highlights: -40, shadows: 12, contrast: 18, blackPoint: 14, warmth: -8
        ).apply), grain: 0, vignette: 0),

        // Bright holiday light: airy, warm, a little more colour.
        FilmPreset(id: "sunny", name: "Sunny", lut: .generate(Recipe.photos(
            exposure: 8, brilliance: 24, highlights: -32, shadows: 22, contrast: -10, vibrance: 10, warmth: 20
        ).apply), grain: 0, vignette: 0),

        // Lakes and greenery: richer colour, open shadows.
        FilmPreset(id: "greenery", name: "Greenery", lut: .generate(Recipe.photos(
            exposure: -6, brilliance: 18, highlights: -40, shadows: 20, contrast: 10, vibrance: 18, warmth: 8
        ).apply), grain: 0, vignette: 0),

        // Dark, warm indoor mood: deep blacks, amber cast.
        FilmPreset(id: "ember", name: "Ember", lut: .generate(Recipe.photos(
            exposure: -18, brilliance: -8, highlights: -35, shadows: -10, contrast: 18, blackPoint: 20, warmth: 18
        ).apply), grain: 0, vignette: 0),

        // Early digital camera snapshot: contrasty, slightly muted.
        FilmPreset(id: "digicam", name: "Digicam", lut: .generate(Recipe.photos(
            exposure: -8, brilliance: 8, highlights: -20, shadows: 10, contrast: 20, blackPoint: 12, saturation: -6
        ).apply), grain: 0, vignette: 0),

        // Night streets: clean glow, saturated, magenta-leaning.
        FilmPreset(id: "night-out", name: "Night Out", lut: .generate(Recipe.photos(
            exposure: 21, brilliance: 14, highlights: -85, contrast: -3, brightness: -10, saturation: 22, vibrance: 21,
            warmth: 7, tint: 16
        ).apply), grain: 0, vignette: 0),

        // Unreal sunset sky: very saturated, crisp.
        FilmPreset(id: "vivid", name: "Vivid", lut: .generate(Recipe.photos(
            exposure: -23, brilliance: -23, highlights: -8, shadows: 19, contrast: 17, saturation: 58, vibrance: 100,
            tint: 24, definition: 45
        ).apply), grain: 0, vignette: 0),

        // Old photo: dark, washed-out blacks, heavy vignette.
        FilmPreset(id: "old-photo", name: "Old Photo", lut: .generate(Recipe.photos(
            exposure: -60, brilliance: -15, highlights: -29, shadows: -20, contrast: -5, brightness: -23, blackPoint: -55,
            vibrance: 20, tint: -13
        ).apply), grain: 0, vignette: 0.6),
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

    /// Positive lightens the midtones (shadows and whites stay put), negative darkens.
    static func brighten(_ c: SIMD3<Float>, _ amount: Float) -> SIMD3<Float> {
        let gamma = amount >= 0 ? 1 - amount * 0.8 : 1 - amount
        return SIMD3(pow(max(c.x, 0), gamma), pow(max(c.y, 0), gamma), pow(max(c.z, 0), gamma))
    }

    /// Positive warms (more red, less blue), negative cools. Scales the
    /// channels rather than adding to them, so black stays neutral.
    static func warm(_ c: SIMD3<Float>, _ amount: Float) -> SIMD3<Float> {
        c * SIMD3(1 + amount, 1 + amount * 0.25, 1 - amount)
    }
}

/// Base looks that community recipes start from. Our own approximations of
/// common styles, written with the `Look` helpers.
enum BaseLook {
    /// Pink highlights, blue shadows, a little more colour and contrast.
    static func pinkHighlights(_ c: SIMD3<Float>) -> SIMD3<Float> {
        var c = Look.splitTone(c, shadows: [-0.01, 0, 0.04], highlights: [0.04, 0, 0.02])
        c = Look.saturate(c, 1.1)
        return Look.brighten(Look.sCurve(c, 0.15), 0.05)
    }

    /// Warm brown vintage.
    static func warmBrown(_ c: SIMD3<Float>) -> SIMD3<Float> {
        var c = Look.warm(c, 0.06)
        c = Look.saturate(c, 0.8)
        return Look.splitTone(c, shadows: [0.03, 0.015, -0.01], highlights: [0.02, 0.01, -0.01])
    }

    /// Warm golden cream.
    static func golden(_ c: SIMD3<Float>) -> SIMD3<Float> {
        let c = Look.splitTone(Look.warm(c, 0.05), shadows: .zero, highlights: [0.03, 0.02, -0.02])
        return Look.saturate(c, 0.9)
    }

    /// Faded, slightly cool retro print.
    static func retroFade(_ c: SIMD3<Float>) -> SIMD3<Float> {
        let c = Look.splitTone(Look.saturate(c, 0.85), shadows: [-0.01, 0.0, 0.03], highlights: [0.02, 0.01, 0])
        return Look.fade(c, blacks: 0.06, whites: 0.98)
    }

    /// Cool, deeper shadows.
    static func coolShadows(_ c: SIMD3<Float>) -> SIMD3<Float> {
        Look.sCurve(Look.splitTone(c, shadows: [-0.02, 0, 0.04], highlights: .zero), 0.2)
    }

    /// Mellow, muted, warm and slightly flat.
    static func mellow(_ c: SIMD3<Float>) -> SIMD3<Float> {
        let c = Look.warm(Look.saturate(c, 0.8), 0.03)
        return Look.fade(Look.sCurve(c, -0.1), blacks: 0.05, whites: 1)
    }

    /// Bright, soft pastel with a faint pink in the highlights.
    static func softPastel(_ c: SIMD3<Float>) -> SIMD3<Float> {
        let c = Look.saturate(Look.brighten(c, 0.1), 0.85)
        return Look.splitTone(c, shadows: .zero, highlights: [0.02, 0, 0.01])
    }

    /// Black and white with strong contrast.
    static func contrastyMono(_ c: SIMD3<Float>) -> SIMD3<Float> {
        let y = simd_dot(c, [0.4, 0.45, 0.15])
        return Look.sCurve(SIMD3(repeating: y), 0.3)
    }
}
