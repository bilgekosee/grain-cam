import CoreGraphics

/// A framing template: lines drawn over the preview, and the places the
/// main subject should sit. All positions are normalized to the frame:
/// 0...1, origin top-left, y pointing down.
struct Composition: Identifiable, Equatable {
    /// Where a subject is meant to sit.
    enum Anchor: Equatable {
        /// An exact spot, such as a rule-of-thirds crossing.
        case point(CGPoint)
        /// Anywhere on a vertical line at this x.
        case vertical(CGFloat)
        /// Anywhere on a horizontal line at this y.
        case horizontal(CGFloat)

        /// The closest spot on this anchor to `p`.
        func target(for p: CGPoint) -> CGPoint {
            switch self {
            case .point(let point): point
            case .vertical(let x): CGPoint(x: x, y: p.y)
            case .horizontal(let y): CGPoint(x: p.x, y: y)
            }
        }
    }

    /// What the subject is. Portrait framings aim the face, others any subject.
    enum Focus { case anySubject, face }

    struct Line: Equatable {
        let from: CGPoint
        let to: CGPoint
        /// Main lines are drawn stronger than helper lines.
        var isMain = true
    }

    let id: String
    let name: String
    let hint: String
    let lines: [Line]
    let anchors: [Anchor]
    var focus: Focus = .anySubject
    /// Shows a top-down bubble level instead of the horizon level.
    var topDown = false

    /// The anchor target closest to `subject`.
    func target(for subject: CGPoint) -> CGPoint? {
        anchors
            .map { $0.target(for: subject) }
            .min { $0.distance(to: subject) < $1.distance(to: subject) }
    }

    static func == (a: Composition, b: Composition) -> Bool { a.id == b.id }
}

extension Composition {
    private static let third: CGFloat = 1 / 3
    private static let twoThirds: CGFloat = 2 / 3

    private static func v(_ x: CGFloat, main: Bool = true) -> Line {
        Line(from: CGPoint(x: x, y: 0), to: CGPoint(x: x, y: 1), isMain: main)
    }

    private static func h(_ y: CGFloat, main: Bool = true) -> Line {
        Line(from: CGPoint(x: 0, y: y), to: CGPoint(x: 1, y: y), isMain: main)
    }

    static let none = Composition(id: "none", name: "Kapalı", hint: "", lines: [], anchors: [])

    /// Not drawn itself: `resolved(...)` picks a real composition from the scene.
    static let auto = Composition(id: "auto", name: "Otomatik", hint: "", lines: [], anchors: [])

    /// For `auto`, the composition that suits what the camera sees.
    func resolved(hasFace: Bool, isFlat: Bool) -> Composition {
        guard self == .auto else { return self }
        if isFlat { return .topDown }
        if hasFace { return .portrait }
        return .thirds
    }

    static let thirds = Composition(
        id: "thirds", name: "Üçte Bir",
        hint: "Konuyu çizgilerin kesiştiği noktalardan birine yerleştir.",
        lines: [v(third), v(twoThirds), h(third), h(twoThirds)],
        anchors: [third, twoThirds].flatMap { x in
            [third, twoThirds].map { y in .point(CGPoint(x: x, y: y)) }
        })

    static let center = Composition(
        id: "center", name: "Merkez",
        hint: "Simetrik sahnelerde konuyu tam ortaya al.",
        lines: [v(0.5), h(0.5), v(third, main: false), v(twoThirds, main: false)],
        anchors: [.point(CGPoint(x: 0.5, y: 0.5))])

    static let leftThird = Composition(
        id: "left-third", name: "Sol Dikey",
        hint: "Konu sol çizgide, sağ taraf nefes alsın.",
        lines: [v(third)],
        anchors: [.vertical(third)])

    static let rightThird = Composition(
        id: "right-third", name: "Sağ Dikey",
        hint: "Konu sağ çizgide, sol taraf nefes alsın.",
        lines: [v(twoThirds)],
        anchors: [.vertical(twoThirds)])

    static let portrait = Composition(
        id: "portrait", name: "Portre",
        hint: "Gözler üst çizgide, yüz ortada olsun.",
        lines: [h(0.3), v(0.5, main: false), h(0.85, main: false)],
        anchors: [.point(CGPoint(x: 0.5, y: 0.32))],
        focus: .face)

    static let lowHorizon = Composition(
        id: "low-horizon", name: "Alçak Ufuk",
        hint: "Ufku alt çizgiye koy, gökyüzü kadrajın çoğunu alsın.",
        lines: [h(twoThirds), v(third, main: false), v(twoThirds, main: false)],
        anchors: [.vertical(third), .vertical(twoThirds)])

    static let highHorizon = Composition(
        id: "high-horizon", name: "Yüksek Ufuk",
        hint: "Ufku üst çizgiye koy, ön plan öne çıksın.",
        lines: [h(third), v(third, main: false), v(twoThirds, main: false)],
        anchors: [.vertical(third), .vertical(twoThirds)])

    static let topDown = Composition(
        id: "top-down", name: "Üstten",
        hint: "Telefonu masaya paralel tut, tabağı ortala.",
        lines: [v(0.5, main: false), h(0.5, main: false)],
        anchors: [.point(CGPoint(x: 0.5, y: 0.5))],
        topDown: true)

    static let all: [Composition] = [
        .auto, .none, .thirds, .center, .leftThird, .rightThird,
        .portrait, .lowHorizon, .highHorizon, .topDown,
    ]
}

extension CGPoint {
    func distance(to other: CGPoint) -> CGFloat {
        hypot(x - other.x, y - other.y)
    }
}
