import SwiftUI

/// Draws the composition over the preview: its lines, the target spot, the
/// detected subject, an arrow from one to the other, and a level.
/// Purely visual; nothing here ends up in the saved photo.
struct GuideOverlay: View {
    /// What the user picked; may be `.auto`.
    let selected: Composition
    let subject: SceneSubject?
    /// Size of the camera image the subject was found in, for mapping it
    /// into the aspect-filled preview.
    let imageSize: CGSize
    @ObservedObject var level: LevelMonitor

    @State private var wasAligned = false

    /// What is drawn: for "Otomatik", the composition that suits the scene.
    private var composition: Composition {
        selected.resolved(hasFace: subject?.isFace == true, isFlat: level.isFlat)
    }

    private let accent = Color(red: 1.0, green: 0.84, blue: 0.35)
    private let good = Color(red: 0.35, green: 0.9, blue: 0.5)

    var body: some View {
        GeometryReader { geo in
            let size = geo.size
            let mapped = subject.map { mapToView($0, viewSize: size) }
            let guidance = mapped.flatMap {
                Guidance(composition: composition, subject: $0.center, wasAligned: wasAligned)
            }
            let aligned = guidance?.isAligned == true

            ZStack {
                Canvas { context, canvasSize in
                    drawLines(in: &context, size: canvasSize, aligned: aligned)
                    if let mapped, let guidance {
                        drawSubject(mapped, in: &context, size: canvasSize, aligned: aligned)
                        drawArrow(guidance, in: &context, size: canvasSize)
                    }
                }

                if composition.topDown && level.isFlat && level.isAvailable {
                    bubbleLevel
                } else if !composition.lines.isEmpty && level.isAvailable && !level.isFlat {
                    horizonLevel(width: size.width)
                }

                VStack(spacing: 6) {
                    if selected == .auto {
                        Text("OTOMATİK · \(composition.name.uppercased(with: Locale(identifier: "tr_TR")))")
                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                            .tracking(1)
                            .foregroundStyle(.white.opacity(0.9))
                            .padding(.horizontal, 8).padding(.vertical, 3)
                            .background(.black.opacity(0.45), in: Capsule())
                    }
                    hintBadge(guidance: guidance)
                    Spacer()
                }
                .padding(.top, 12)
            }
            .onChange(of: aligned) { _, now in wasAligned = now }
            .sensoryFeedback(.success, trigger: aligned) { _, now in now }
            .animation(.easeOut(duration: 0.15), value: aligned)
        }
        .allowsHitTesting(false)
    }

    // MARK: Drawing

    private func drawLines(in context: inout GraphicsContext, size: CGSize, aligned: Bool) {
        for line in composition.lines {
            var path = Path()
            path.move(to: CGPoint(x: line.from.x * size.width, y: line.from.y * size.height))
            path.addLine(to: CGPoint(x: line.to.x * size.width, y: line.to.y * size.height))
            let color: Color = aligned && line.isMain ? good : .white
            context.stroke(path, with: .color(color.opacity(line.isMain ? 0.75 : 0.3)),
                           style: StrokeStyle(lineWidth: line.isMain ? 1 : 0.75, dash: line.isMain ? [] : [4, 4]))
        }
    }

    private func drawSubject(_ subject: SceneSubject, in context: inout GraphicsContext, size: CGSize, aligned: Bool) {
        let rect = CGRect(x: subject.box.minX * size.width, y: subject.box.minY * size.height,
                          width: subject.box.width * size.width, height: subject.box.height * size.height)
        // Corner brackets rather than a full box, so the subject stays visible.
        let corner = min(18, rect.width / 3, rect.height / 3)
        var path = Path()
        for (p, dx, dy) in [(CGPoint(x: rect.minX, y: rect.minY), 1.0, 1.0),
                            (CGPoint(x: rect.maxX, y: rect.minY), -1.0, 1.0),
                            (CGPoint(x: rect.minX, y: rect.maxY), 1.0, -1.0),
                            (CGPoint(x: rect.maxX, y: rect.maxY), -1.0, -1.0)] {
            path.move(to: CGPoint(x: p.x + dx * corner, y: p.y))
            path.addLine(to: p)
            path.addLine(to: CGPoint(x: p.x, y: p.y + dy * corner))
        }
        context.stroke(path, with: .color(aligned ? good : accent), lineWidth: 2)
    }

    private func drawArrow(_ guidance: Guidance, in context: inout GraphicsContext, size: CGSize) {
        let target = CGPoint(x: guidance.target.x * size.width, y: guidance.target.y * size.height)
        let from = CGPoint(x: guidance.subject.x * size.width, y: guidance.subject.y * size.height)

        // Target ring.
        let ring = CGRect(x: target.x - 14, y: target.y - 14, width: 28, height: 28)
        context.stroke(Path(ellipseIn: ring), with: .color(guidance.isAligned ? good : .white), lineWidth: 2)

        guard !guidance.isAligned else {
            context.fill(Path(ellipseIn: ring.insetBy(dx: 8, dy: 8)), with: .color(good))
            return
        }

        // Arrow from the subject to just outside the ring.
        let angle = atan2(target.y - from.y, target.x - from.x)
        let end = CGPoint(x: target.x - cos(angle) * 16, y: target.y - sin(angle) * 16)
        var shaft = Path()
        shaft.move(to: from)
        shaft.addLine(to: end)
        context.stroke(shaft, with: .color(accent), style: StrokeStyle(lineWidth: 2.5, lineCap: .round))

        var head = Path()
        let headLength: CGFloat = 10
        head.move(to: end)
        head.addLine(to: CGPoint(x: end.x - cos(angle - .pi / 6) * headLength, y: end.y - sin(angle - .pi / 6) * headLength))
        head.move(to: end)
        head.addLine(to: CGPoint(x: end.x - cos(angle + .pi / 6) * headLength, y: end.y - sin(angle + .pi / 6) * headLength))
        context.stroke(head, with: .color(accent), style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
    }

    // MARK: Levels

    /// A short line that stays parallel to the real horizon. Green when the phone is straight.
    private func horizonLevel(width: CGFloat) -> some View {
        let isLevel = abs(level.roll) < 1
        return VStack(spacing: 6) {
            Capsule()
                .fill(isLevel ? good : Color.white.opacity(0.85))
                .frame(width: width * 0.36, height: 2)
                .rotationEffect(.degrees(-level.roll))
            if !isLevel {
                Text("\(Int(level.roll.rounded()))°")
                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.85))
            }
        }
        .animation(.linear(duration: 0.1), value: level.roll)
    }

    /// For top-down shots: the dot sits in the ring when the phone is parallel to the table.
    private var bubbleLevel: some View {
        let isLevel = hypot(level.bubble.x, level.bubble.y) < 0.12
        let range: CGFloat = 34
        return ZStack {
            Circle().stroke(Color.white.opacity(0.7), lineWidth: 1.5).frame(width: 30, height: 30)
            Circle()
                .fill(isLevel ? good : accent)
                .frame(width: 14, height: 14)
                .offset(x: level.bubble.x * range, y: level.bubble.y * range)
        }
        .animation(.linear(duration: 0.1), value: level.bubble)
    }

    @ViewBuilder
    private func hintBadge(guidance: Guidance?) -> some View {
        let text: String = {
            if let guidance { return guidance.text }
            if composition.topDown && level.isFlat {
                return hypot(level.bubble.x, level.bubble.y) < 0.12 ? "Düz, çek!" : "Noktayı halkaya getir"
            }
            return composition.hint
        }()
        if !text.isEmpty {
            Text(text)
                .font(.system(size: 13, weight: .medium))
                .padding(.horizontal, 12).padding(.vertical, 6)
                .background(.black.opacity(0.45), in: Capsule())
                .foregroundStyle(guidance?.isAligned == true ? good : .white)
                // No text cross-fade: the hint can change several times a
                // second and overlapping words are unreadable.
                .transaction { $0.animation = nil }
        }
    }

    // MARK: Mapping

    /// The preview aspect-fills the camera image into the view; map a
    /// subject found in image coordinates into view-normalized coordinates.
    private func mapToView(_ subject: SceneSubject, viewSize: CGSize) -> SceneSubject {
        guard imageSize.width > 0, imageSize.height > 0, viewSize.width > 0, viewSize.height > 0 else { return subject }
        let scale = max(viewSize.width / imageSize.width, viewSize.height / imageSize.height)
        let shown = CGSize(width: imageSize.width * scale, height: imageSize.height * scale)
        let offset = CGPoint(x: (viewSize.width - shown.width) / 2, y: (viewSize.height - shown.height) / 2)

        func map(_ p: CGPoint) -> CGPoint {
            CGPoint(x: (p.x * shown.width + offset.x) / viewSize.width,
                    y: (p.y * shown.height + offset.y) / viewSize.height)
        }
        let origin = map(subject.box.origin)
        let corner = map(CGPoint(x: subject.box.maxX, y: subject.box.maxY))
        return SceneSubject(center: map(subject.center),
                            box: CGRect(x: origin.x, y: origin.y, width: corner.x - origin.x, height: corner.y - origin.y),
                            isFace: subject.isFace)
    }
}
