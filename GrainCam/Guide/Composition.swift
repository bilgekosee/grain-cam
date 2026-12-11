import CoreGraphics

/// A fixed framing template the user can pick by hand: lines over the
/// preview and the places the subject should sit. Scene modes build their
/// own lines and anchors in `GuidePlan`. All positions are normalized to
/// the frame: 0...1, origin top-left, y down.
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

    struct Line: Equatable {
        let from: CGPoint
        let to: CGPoint
        /// Main lines are drawn solid; helper lines dashed and fainter.
        var isMain = true

        static func vertical(_ x: CGFloat, main: Bool = true) -> Line {
            Line(from: CGPoint(x: x, y: 0), to: CGPoint(x: x, y: 1), isMain: main)
        }

        static func horizontal(_ y: CGFloat, main: Bool = true) -> Line {
            Line(from: CGPoint(x: 0, y: y), to: CGPoint(x: 1, y: y), isMain: main)
        }
    }

    let id: String
    let name: String
    let hint: String
    let lines: [Line]
    let anchors: [Anchor]

    static func == (a: Composition, b: Composition) -> Bool { a.id == b.id }
}

extension Composition {
    static let third: CGFloat = 1 / 3
    static let twoThirds: CGFloat = 2 / 3

    static let thirds = Composition(
        id: "thirds", name: "Üçte Bir",
        hint: "Konuyu çizgilerin kesiştiği noktalardan birine yerleştir.",
        lines: [.vertical(third), .vertical(twoThirds), .horizontal(third), .horizontal(twoThirds)],
        anchors: [third, twoThirds].flatMap { x in
            [third, twoThirds].map { y in .point(CGPoint(x: x, y: y)) }
        })

    static let center = Composition(
        id: "center", name: "Merkez",
        hint: "Simetrik sahnelerde konuyu tam ortaya al.",
        lines: [.vertical(0.5), .horizontal(0.5), .vertical(third, main: false), .vertical(twoThirds, main: false)],
        anchors: [.point(CGPoint(x: 0.5, y: 0.5))])

    static let leftThird = Composition(
        id: "left-third", name: "Sol Dikey",
        hint: "Konu sol çizgide, sağ taraf nefes alsın.",
        lines: [.vertical(third)],
        anchors: [.vertical(third)])

    static let rightThird = Composition(
        id: "right-third", name: "Sağ Dikey",
        hint: "Konu sağ çizgide, sol taraf nefes alsın.",
        lines: [.vertical(twoThirds)],
        anchors: [.vertical(twoThirds)])
}

extension CGPoint {
    func distance(to other: CGPoint) -> CGFloat {
        hypot(x - other.x, y - other.y)
    }
}
