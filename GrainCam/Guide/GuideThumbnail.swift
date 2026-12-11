import SwiftUI

/// A small diagram of a guide mode for the picker: its lines and the frame
/// the subject goes in, so each mode can be told apart at a glance.
struct GuideThumbnail: View {
    let mode: GuideMode
    let isSelected: Bool

    var body: some View {
        VStack(spacing: 4) {
            ZStack {
                RoundedRectangle(cornerRadius: 6)
                    .fill(Color.white.opacity(isSelected ? 0.22 : 0.08))
                if let plan = GuidePlan.make(mode: mode, reading: SceneReading(), topDown: false) {
                    Canvas { context, size in draw(plan, in: &context, size: size) }
                }
                if let symbol {
                    Image(systemName: symbol)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.9))
                }
            }
            .frame(width: 42, height: 56)
            .clipShape(RoundedRectangle(cornerRadius: 6))
            .overlay {
                RoundedRectangle(cornerRadius: 6)
                    .stroke(isSelected ? Color.white : Color.clear, lineWidth: 1.5)
            }

            Text(mode.name)
                .font(.system(size: 11, weight: isSelected ? .semibold : .regular))
                .foregroundStyle(isSelected ? .white : .white.opacity(0.6))
                .lineLimit(1)
        }
        .frame(width: 58)
    }

    private var symbol: String? {
        switch mode {
        case .auto: "wand.and.stars"
        case .off: "eye.slash"
        case .scene(.landscape): "mountain.2"
        case .scene(.person): "figure.stand"
        case .scene(.portrait): "person.crop.circle"
        case .scene(.food): "fork.knife"
        case .scene(.drink): "cup.and.saucer"
        case .scene(.architecture): "building.2"
        default: nil
        }
    }

    private func draw(_ plan: GuidePlan, in context: inout GraphicsContext, size: CGSize) {
        // Auto changes with the scene; a diagram of one scene would mislead.
        guard mode != .auto else { return }
        func point(_ p: CGPoint) -> CGPoint { CGPoint(x: p.x * size.width, y: p.y * size.height) }
        for line in plan.lines {
            var path = Path()
            path.move(to: point(line.from))
            path.addLine(to: point(line.to))
            context.stroke(path, with: .color(.white.opacity(line.isMain ? 0.7 : 0.3)), lineWidth: 0.75)
        }
        if let slot = plan.slot {
            let rect = CGRect(origin: point(slot.origin),
                              size: CGSize(width: slot.width * size.width, height: slot.height * size.height))
            context.stroke(Path(rect), with: .color(.white.opacity(0.9)),
                           style: StrokeStyle(lineWidth: 1, dash: [2.5, 2]))
        }
    }
}
