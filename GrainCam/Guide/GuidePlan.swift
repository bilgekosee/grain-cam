import CoreGraphics

/// What the user picked in the KOMPOZİSYON strip.
enum GuideMode: Equatable {
    /// Recognize the scene and use its rules.
    case auto
    case off
    /// Use one scene's rules whatever the camera sees.
    case scene(SceneKind)
    /// A plain template.
    case template(Composition)

    var name: String {
        switch self {
        case .auto: "Otomatik"
        case .off: "Kapalı"
        case .scene(let kind): kind.title
        case .template(let composition): composition.name
        }
    }

    static let all: [GuideMode] = [
        .auto, .off,
        .scene(.landscape), .scene(.person), .scene(.portrait),
        .scene(.food), .scene(.drink), .scene(.architecture),
        .template(.thirds), .template(.center), .template(.leftThird), .template(.rightThird),
    ]
}

/// The phone tilt a scene wants, in `LevelMonitor.pitch` degrees.
struct AngleGoal: Equatable {
    let range: ClosedRange<Double>
    /// Shown when the camera points too far up (pitch below the range).
    let tooUp: String
    /// Shown when the camera points too far down (pitch above the range).
    let tooDown: String

    /// nil when the angle is good.
    func message(for pitch: Double) -> String? {
        if pitch < range.lowerBound { return tooUp }
        if pitch > range.upperBound { return tooDown }
        return nil
    }
}

/// Everything the overlay needs for one frame: what to draw, which part of
/// the subject to move where, and what to say. Built from the photography
/// rules of each scene kind. Positions are view-normalized (0...1, top-left).
struct GuidePlan: Equatable {
    /// Shown over the preview, e.g. "OTOMATİK · İÇECEK".
    var title: String
    var lines: [Composition.Line]
    var anchors: [Composition.Anchor]
    /// The point of the subject that should land on an anchor (the eyes in
    /// a portrait, the middle of a cup...). nil when nothing is found yet.
    var focus: CGPoint?
    /// Drawn with corner brackets.
    var focusBox: CGRect?
    /// What to do, when there is no arrow to follow.
    var hint: String
    /// The dashed frame the subject should fill. With a subject in view it is
    /// the subject's own box moved onto the target, so the brackets slide
    /// into it; without one, the size and place the scene suggests.
    var slot: CGRect?
    var angle: AngleGoal?
    /// Top-down shot: show the bubble level.
    var bubble = false
    var horizonLevel = false
    /// A framing mistake that matters more than the arrow.
    var warning: String?

    private static let third = Composition.third
    private static let twoThirds = Composition.twoThirds

    /// The anchor spot closest to the subject, where the arrow points.
    var target: CGPoint? {
        guard let focus else { return nil }
        return anchors.map { $0.target(for: focus) }
            .min { $0.distance(to: focus) < $1.distance(to: focus) }
    }

    /// nil for `.off`.
    /// `topDown`: the camera points (nearly) straight down
    /// (`LevelMonitor.isFlat`, which has hysteresis so the plan does not flicker).
    static func make(mode: GuideMode, reading r: SceneReading, topDown: Bool) -> GuidePlan? {
        guard var plan = basePlan(mode: mode, reading: r, topDown: topDown) else { return nil }
        if let focus = plan.focus, let box = plan.focusBox, let target = plan.target {
            plan.slot = box.offsetBy(dx: target.x - focus.x, dy: target.y - focus.y)
        }
        return plan
    }

    private static func basePlan(mode: GuideMode, reading r: SceneReading, topDown: Bool) -> GuidePlan? {
        switch mode {
        case .off:
            return nil
        case .auto:
            var plan = scene(r.kind, reading: r, topDown: topDown)
            plan.title = "Otomatik · \(plan.title)"
            return plan
        case .scene(let kind):
            return scene(kind, reading: r, topDown: topDown)
        case .template(let composition):
            let box = r.face?.box ?? r.body ?? r.object
            return GuidePlan(title: composition.name, lines: composition.lines, anchors: composition.anchors,
                             focus: box.map { CGPoint(x: $0.midX, y: $0.midY) }, focusBox: box,
                             hint: composition.hint, horizonLevel: true)
        }
    }

    // MARK: Scene rules

    private static func scene(_ kind: SceneKind, reading r: SceneReading, topDown: Bool) -> GuidePlan {
        switch kind {
        case .portrait: portrait(r)
        case .person: person(r)
        case .landscape: landscape(r)
        case .food: food(r, topDown: topDown)
        case .drink: drink(r, topDown: topDown)
        case .architecture: architecture(r)
        case .general: general(r)
        }
    }

    /// Eyes on the upper third. Facing the camera: centred. Turned: on the
    /// third away from where they look, so there is room in front of the face.
    private static func portrait(_ r: SceneReading) -> GuidePlan {
        let title = SceneKind.portrait.title
        guard let face = r.face else {
            return GuidePlan(title: title, lines: [.horizontal(third), .vertical(0.5, main: false)],
                             anchors: [], hint: "Yüzü kadraja al, gözler üst çizgide olsun.",
                             slot: CGRect(x: 0.36, y: 0.2, width: 0.28, height: 0.3), horizonLevel: true)
        }
        let x: CGFloat = face.facing > 0 ? third : (face.facing < 0 ? twoThirds : 0.5)
        var plan = GuidePlan(
            title: title,
            lines: [.horizontal(third), .vertical(x), .vertical(x == 0.5 ? third : 0.5, main: false)],
            anchors: [.point(CGPoint(x: x, y: third))],
            focus: CGPoint(x: face.box.midX, y: face.eyeLineY),
            focusBox: face.box,
            hint: face.facing == 0 ? "Gözleri üst çizgiye getir." : "Baktığı yönde boşluk bırak, gözler üst çizgide.",
            horizonLevel: true)
        // Headroom: a little space above the head, not a lot. Judged where the
        // head will be once the eyes are on the line, so it never competes
        // with the arrow while the face is still being moved into place.
        let headTop = face.box.minY + (third - face.eyeLineY)
        if headTop < 0.02 {
            plan.warning = "Başın üstü kesiliyor, biraz uzaklaş"
        } else if headTop > 0.3 {
            plan.warning = "Başın üstünde çok boşluk var, biraz yaklaş"
        }
        return plan
    }

    /// Person in a scene (often a landscape): on a vertical third with room
    /// in front of them; outdoors, the horizon on the lower third and never
    /// through the head or neck; feet not cut off.
    private static func person(_ r: SceneReading) -> GuidePlan {
        let title = SceneKind.person.title
        var lines: [Composition.Line] = [.vertical(third), .vertical(twoThirds)]
        if r.outdoors { lines.append(.horizontal(twoThirds)) }
        let hint = r.outdoors
            ? "Kişi bir dikey çizgide, ufuk alt çizgide olsun."
            : "Kişiyi bir çizgiye al, baktığı yönde boşluk kalsın."

        guard let box = r.body ?? r.face?.box else {
            return GuidePlan(title: title, lines: lines, anchors: [], hint: hint,
                             slot: CGRect(x: third - 0.09, y: 0.3, width: 0.18, height: 0.6), horizonLevel: true)
        }
        let facing = r.face?.facing ?? 0
        let anchors: [Composition.Anchor] = switch facing {
        case 1: [.vertical(third)]
        case -1: [.vertical(twoThirds)]
        default: [.vertical(third), .vertical(twoThirds)]
        }
        var plan = GuidePlan(title: title, lines: lines, anchors: anchors,
                             focus: CGPoint(x: box.midX, y: box.midY), focusBox: box,
                             hint: hint, horizonLevel: true)

        let head = r.face?.box ?? CGRect(x: box.minX, y: box.minY, width: box.width, height: box.height * 0.16)
        if r.outdoors, head.minY - 0.02 < twoThirds, twoThirds < head.maxY + 0.05 {
            // The line marks where the horizon should go; if the head sits on
            // it, lining the horizon up would cut through the head.
            plan.warning = "Ufuk çizgisi başından geçiyor, kamerayı biraz alçalt"
        } else if let body = r.body, body.maxY > 0.985, body.height > 0.45 {
            plan.warning = "Ayaklar kesiliyor, biraz geri çekil"
        }
        return plan
    }

    /// Horizon on a third, never in the middle: low when the sky is the
    /// show, high when the ground is. A tree or rock on a vertical third.
    private static func landscape(_ r: SceneReading) -> GuidePlan {
        let horizon = r.skyHeavy ? twoThirds : third
        let object = r.object.flatMap { $0.width * $0.height < 0.25 ? $0 : nil }
        return GuidePlan(
            title: SceneKind.landscape.title,
            lines: [.horizontal(horizon), .vertical(third, main: false), .vertical(twoThirds, main: false)],
            anchors: object == nil ? [] : [.vertical(third), .vertical(twoThirds)],
            focus: object.map { CGPoint(x: $0.midX, y: $0.midY) }, focusBox: object,
            hint: r.skyHeavy ? "Gökyüzü güzel: ufku alt çizgiye koy." : "Ön plan güzel: ufku üst çizgiye koy.",
            horizonLevel: true)
    }

    /// Plates and bowls from straight above, centred. Layered food (burgers,
    /// cakes) from about 45°.
    private static func food(_ r: SceneReading, topDown: Bool) -> GuidePlan {
        let title = SceneKind.food.title
        let focus = r.object.map { CGPoint(x: $0.midX, y: $0.midY) }
        if topDown {
            return GuidePlan(title: "\(title) · Üstten",
                             lines: [.vertical(0.5, main: false), .horizontal(0.5, main: false)],
                             anchors: [.point(CGPoint(x: 0.5, y: 0.5))], focus: focus, focusBox: r.object,
                             hint: "Tam üstten çek, tabağı ortala.",
                             slot: CGRect(x: 0.2, y: 0.3, width: 0.6, height: 0.45), bubble: true)
        }
        return GuidePlan(
            title: "\(title) · 45°",
            lines: [.horizontal(twoThirds, main: false), .vertical(third, main: false), .vertical(twoThirds, main: false)],
            anchors: [.point(CGPoint(x: 0.5, y: 0.58))], focus: focus, focusBox: r.object,
            hint: "Katlı yemekleri 45°'den çek; tabaklar için telefonu üstten tut.",
            slot: CGRect(x: 0.2, y: 0.4, width: 0.6, height: 0.36),
            angle: AngleGoal(range: 35...55,
                             tooUp: "Telefonu yükselt, yemeğe 45°'den bak",
                             tooDown: "Biraz daha yandan çek (45°)"))
    }

    /// The L: the glass on a lower third crossing with space above it, the
    /// table edge along the bottom line, shot from the side or slightly
    /// above. Latte art from straight above.
    private static func drink(_ r: SceneReading, topDown: Bool) -> GuidePlan {
        let title = SceneKind.drink.title
        let focus = r.object.map { CGPoint(x: $0.midX, y: $0.midY) }
        if topDown {
            return GuidePlan(title: "\(title) · Üstten",
                             lines: [.vertical(0.5, main: false), .horizontal(0.5, main: false)],
                             anchors: [.point(CGPoint(x: 0.5, y: 0.5))], focus: focus, focusBox: r.object,
                             hint: "Köpük desenini tam üstten çek.",
                             slot: CGRect(x: 0.25, y: 0.31, width: 0.5, height: 0.375), bubble: true)
        }
        return GuidePlan(
            title: "\(title) · L",
            lines: [.horizontal(twoThirds), .vertical(third, main: false), .vertical(twoThirds, main: false)],
            anchors: [.point(CGPoint(x: third, y: 0.6)), .point(CGPoint(x: twoThirds, y: 0.6))],
            focus: focus, focusBox: r.object,
            hint: "Bardak alt köşede, üstünde boşluk kalsın; masa kenarı alt çizgide.",
            slot: CGRect(x: third - 0.13, y: 0.42, width: 0.26, height: 0.32),
            angle: AngleGoal(range: -5...30,
                             tooUp: "Kamerayı biraz aşağı eğ",
                             tooDown: "Telefonu dikleştir, bardağı yandan göster"),
            horizonLevel: true)
    }

    /// Keep the phone upright so vertical lines stay vertical; symmetric
    /// facades centred.
    private static func architecture(_ r: SceneReading) -> GuidePlan {
        let object = r.object.flatMap { $0.width * $0.height < 0.5 ? $0 : nil }
        return GuidePlan(
            title: SceneKind.architecture.title,
            lines: [.vertical(0.5), .vertical(third, main: false), .vertical(twoThirds, main: false)],
            anchors: object == nil ? [] : [.vertical(0.5)],
            focus: object.map { CGPoint(x: $0.midX, y: $0.midY) }, focusBox: object,
            hint: "Cepheyi ortala, dikey çizgiler düz kalsın.",
            angle: AngleGoal(range: -4...4,
                             tooUp: "Telefonu dik tut: yukarı bakınca bina yamuk çıkar",
                             tooDown: "Telefonu dik tut, aşağı eğme"),
            horizonLevel: true)
    }

    private static func general(_ r: SceneReading) -> GuidePlan {
        let thirds = Composition.thirds
        return GuidePlan(title: SceneKind.general.title, lines: thirds.lines, anchors: thirds.anchors,
                         focus: r.object.map { CGPoint(x: $0.midX, y: $0.midY) }, focusBox: r.object,
                         hint: thirds.hint, horizonLevel: true)
    }
}
