import simd

/// A look written the way editing apps share them: a list of slider values.
/// Sliders run from -6 to +6 (fade, grain and vignette from 0 to 12), so a
/// recipe from a photo-editing app can be typed in almost as is. The
/// numbers are only close to other apps': each app's sliders differ, so
/// check a recipe by eye on the Simulator test pattern after adding it.
struct Recipe {
    /// Colour change applied before the sliders, standing in for the base
    /// filter a recipe starts from.
    var base: (SIMD3<Float>) -> SIMD3<Float> = { $0 }
    var exposure: Float = 0
    var contrast: Float = 0
    var saturation: Float = 0
    /// Positive = warmer.
    var temperature: Float = 0
    /// Positive = magenta, negative = green.
    var tint: Float = 0
    /// Positive = darker, recovered highlights.
    var highlights: Float = 0
    /// Positive = lifted shadows, negative = deeper.
    var shadows: Float = 0
    /// Positive = more yellow skin, negative = pinker.
    var skinTone: Float = 0
    var fade: Float = 0
    /// Colour pushed into the highlights / shadows (split toning), as an
    /// RGB direction; strength 0...12.
    var highlightTint: (color: SIMD3<Float>, strength: Float)?
    var shadowTint: (color: SIMD3<Float>, strength: Float)?
    /// Midtone brightness, -6...6; shadows and whites stay put.
    var brightness: Float = 0
    /// Positive deepens the blacks (black point), 0...12.
    var blackPoint: Float = 0
    /// Saturation that favours dull colours and spares skin, -6...6.
    var vibrance: Float = 0

    func apply(_ input: SIMD3<Float>) -> SIMD3<Float> {
        var c = base(input)
        if exposure != 0 { c *= pow(2, exposure * 0.05) }
        if temperature != 0 { c = Look.warm(c, temperature * 0.02) }
        if tint != 0 { c *= SIMD3(1 + tint * 0.008, 1 - tint * 0.015, 1 + tint * 0.008) }
        if skinTone != 0 { c = Look.skin(c, skinTone * 0.012) }
        if highlights != 0 { c = Look.highlights(c, highlights * 0.012) }
        if shadows != 0 { c = Look.shadows(c, shadows * 0.02) }
        if brightness != 0 { c = Look.brighten(simd_clamp(c, .zero, .one), brightness * 0.04) }
        if blackPoint != 0 {
            let black = blackPoint * 0.006
            c = (c - SIMD3(repeating: black)) / (1 - black)
        }
        if contrast != 0 { c = Look.sCurve(simd_clamp(c, .zero, .one), contrast * 0.08) }
        if saturation != 0 { c = Look.saturate(c, 1 + saturation * 0.08) }
        if vibrance != 0 { c = Look.vibrance(c, vibrance * 0.1) }
        if let tone = highlightTint {
            c = Look.splitTone(c, shadows: .zero, highlights: Recipe.unit(tone.color) * tone.strength * 0.008)
        }
        if let tone = shadowTint {
            c = Look.splitTone(c, shadows: Recipe.unit(tone.color) * tone.strength * 0.01, highlights: .zero)
        }
        if fade != 0 { c = Look.fade(c, blacks: fade * 0.012, whites: 1 - fade * 0.004) }
        return c
    }

    /// A recipe written with the iPhone Photos app's sliders (-100...100),
    /// mapped onto ours. Definition is local contrast, which a colour LUT
    /// cannot do; it is approximated with a little global contrast.
    static func photos(
        exposure: Float = 0, brilliance: Float = 0, highlights: Float = 0, shadows: Float = 0,
        contrast: Float = 0, brightness: Float = 0, blackPoint: Float = 0, saturation: Float = 0,
        vibrance: Float = 0, warmth: Float = 0, tint: Float = 0, definition: Float = 0
    ) -> Recipe {
        var r = Recipe()
        r.exposure = exposure * 0.1
        // Brilliance lifts shadows and pulls highlights back, like a tone map.
        r.shadows = shadows * 0.05 + brilliance * 0.04
        r.highlights = -highlights * 0.04 + brilliance * 0.02
        r.contrast = contrast * 0.06 + definition * 0.02 - brilliance * 0.01
        // Brilliance also opens the midtones; recipes lean on it to undo a
        // negative exposure.
        r.brightness = brightness * 0.12 + brilliance * 0.08
        r.blackPoint = max(0, blackPoint) * 0.12
        r.fade = max(0, -blackPoint) * 0.12
        r.saturation = saturation * 0.08
        r.vibrance = vibrance * 0.06
        r.temperature = warmth * 0.04
        r.tint = tint * 0.04
        return r
    }

    /// The colour's hue with its brightness removed, so a tint shifts colour
    /// without lightening or darkening.
    private static func unit(_ color: SIMD3<Float>) -> SIMD3<Float> {
        let centred = color - SIMD3(repeating: simd_reduce_add(color) / 3)
        let length = simd_length(centred)
        return length > 0 ? centred / length : .zero
    }

    /// A base look applied at a recipe's preset strength (0...12), where
    /// 12 is the full look and 0 leaves the photo alone.
    static func base(_ strength: Float, _ look: @escaping (SIMD3<Float>) -> SIMD3<Float>) -> (SIMD3<Float>) -> SIMD3<Float> {
        { c in c + (look(c) - c) * min(max(strength / 12, 0), 1) }
    }

    /// A recipe's grain slider (0...12) in `FilmPreset` units.
    static func grain(_ slider: Float) -> Float { slider / 12 }

    static let orange = SIMD3<Float>(1, 0.55, 0)
    static let blue = SIMD3<Float>(0, 0.3, 1)
    static let yellow = SIMD3<Float>(1, 0.9, 0)
    static let green = SIMD3<Float>(0, 1, 0)
}

extension Look {
    /// Shifts colours near skin hue: positive towards yellow, negative pink.
    static func skin(_ c: SIMD3<Float>, _ amount: Float) -> SIMD3<Float> {
        let y = SIMD3(repeating: luma(c))
        let chroma = c - y
        let length = simd_length(chroma)
        guard length > 0.001 else { return c }
        let skinHue = simd_normalize(SIMD3<Float>(0.32, 0.02, -0.34))
        let match = max(0, simd_dot(chroma / length, skinHue))
        let weight = match * match * match * min(1, length * 6)
        return c + SIMD3(0, amount, -amount * 0.6) * weight
    }

    /// Adds colour mostly to dull colours, so already strong colours and
    /// skin do not go garish. Negative mutes dull colours first.
    static func vibrance(_ c: SIMD3<Float>, _ amount: Float) -> SIMD3<Float> {
        let y = SIMD3(repeating: luma(c))
        let chroma = c - y
        let spread = max(c.x, max(c.y, c.z)) - min(c.x, min(c.y, c.z))
        return y + chroma * (1 + amount * (1 - min(1, spread * 2)))
    }

    /// Darkens only the brightest tones (positive) to bring back detail.
    static func highlights(_ c: SIMD3<Float>, _ amount: Float) -> SIMD3<Float> {
        let t = max(0, min(1, (luma(c) - 0.5) / 0.5))
        let weight = t * t * (3 - 2 * t)
        return c * (1 - amount * weight)
    }

    /// Lifts (positive) or deepens (negative) the darkest tones.
    static func shadows(_ c: SIMD3<Float>, _ amount: Float) -> SIMD3<Float> {
        let t = max(0, min(1, luma(c) / 0.5))
        let weight = (1 - t) * (1 - t)
        return amount > 0 ? c + SIMD3(repeating: amount * weight) : c * (1 + amount * 2 * weight)
    }
}
