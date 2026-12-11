import SwiftUI

/// Draws the guide over the preview: the plan's lines, the subject, an arrow
/// to its target, the level and the tips. Purely visual; nothing here ends
/// up in the saved photo (AGENTS.md rule 10).
struct GuideOverlay: View {
    let mode: GuideMode
    let reading: SceneReading
    /// Size of the camera image the reading came from, for mapping it into
    /// the aspect-filled preview.
    let imageSize: CGSize
    @ObservedObject var level: LevelMonitor
    /// Off hides the text tips; lines, warnings and "aligned" still show.
    var showsTips = true

    @State private var wasAligned = false

    private let accent = Color(red: 1.0, green: 0.84, blue: 0.35)
    private let good = Color(red: 0.35, green: 0.9, blue: 0.5)
    private let warn = Color(red: 1.0, green: 0.45, blue: 0.4)

    var body: some View {
        GeometryReader { geo in
            let size = geo.size
            let topDown = level.isAvailable && level.isFlat
            if let plan = GuidePlan.make(mode: mode, reading: reading.mapped { mapToView($0, viewSize: size) }, topDown: topDown) {
                content(plan: plan, size: size)
            }
        }
        .allowsHitTesting(false)
    }

    @ViewBuilder
    private func content(plan: GuidePlan, size: CGSize) -> some View {
        let guidance = Guidance(plan: plan, wasAligned: wasAligned)
        let angleMessage = level.isAvailable ? plan.angle?.message(for: level.pitch) : nil
        let bubbleLevel = hypot(level.bubble.x, level.bubble.y) < 0.12
        let aligned = guidance?.isAligned == true && angleMessage == nil && plan.warning == nil
            && (!plan.bubble || bubbleLevel || !level.isAvailable)

        ZStack {
            Canvas { context, canvasSize in
                drawLines(plan.lines, in: &context, size: canvasSize, aligned: aligned)
                if let slot = plan.slot {
                    drawSlot(slot, in: &context, size: canvasSize, aligned: aligned)
                }
                if let box = plan.focusBox {
                    drawBrackets(box, in: &context, size: canvasSize, aligned: aligned)
                }
                if let guidance {
                    drawArrow(guidance, in: &context, size: canvasSize)
                }
            }

            if plan.bubble && level.isAvailable {
                bubble(isLevel: bubbleLevel)
            } else if plan.horizonLevel && level.isAvailable {
                horizonLevel(width: size.width)
            }

            VStack(spacing: 6) {
                badge(plan.title.uppercased(with: Locale(identifier: "tr_TR")), style: .title)
                if let warning = plan.warning {
                    badge(warning, style: .warning)
                } else if let angleMessage {
                    badge(angleMessage, style: .warning)
                } else if aligned {
                    badge("Tam yerinde, çek!", style: .good)
                } else if !showsTips {
                    EmptyView()
                } else if let guidance {
                    badge(guidance.text, style: .normal)
                } else {
                    badge(plan.bubble && !bubbleLevel ? "Noktayı halkaya getir" : plan.hint, style: .normal)
                }
                Spacer()
                if let pitchText = pitchReadout(plan: plan) {
                    badge(pitchText, style: angleMessage == nil ? .good : .normal)
                        .padding(.bottom, 10)
                }
            }
            .padding(.top, 12)
        }
        .onChange(of: guidance?.isAligned == true) { _, now in wasAligned = now }
        .sensoryFeedback(.success, trigger: aligned) { _, now in now }
        .animation(.easeOut(duration: 0.15), value: aligned)
    }

    // MARK: Drawing

    private func drawLines(_ lines: [Composition.Line], in context: inout GraphicsContext, size: CGSize, aligned: Bool) {
        for line in lines {
            var path = Path()
            path.move(to: CGPoint(x: line.from.x * size.width, y: line.from.y * size.height))
            path.addLine(to: CGPoint(x: line.to.x * size.width, y: line.to.y * size.height))
            let color: Color = aligned && line.isMain ? good : .white
            context.stroke(path, with: .color(color.opacity(line.isMain ? 0.75 : 0.3)),
                           style: StrokeStyle(lineWidth: line.isMain ? 1 : 0.75, dash: line.isMain ? [] : [4, 4]))
        }
    }

    /// The dashed frame the subject should fill; solid green once it does.
    private func drawSlot(_ slot: CGRect, in context: inout GraphicsContext, size: CGSize, aligned: Bool) {
        let rect = CGRect(x: slot.minX * size.width, y: slot.minY * size.height,
                          width: slot.width * size.width, height: slot.height * size.height)
        let path = Path(roundedRect: rect, cornerRadius: 4)
        if aligned {
            context.stroke(path, with: .color(good), lineWidth: 2.5)
        } else {
            context.stroke(path, with: .color(.white.opacity(0.9)), style: StrokeStyle(lineWidth: 2, dash: [7, 5]))
        }
    }

    /// Corner brackets rather than a full box, so the subject stays visible.
    private func drawBrackets(_ box: CGRect, in context: inout GraphicsContext, size: CGSize, aligned: Bool) {
        let rect = CGRect(x: box.minX * size.width, y: box.minY * size.height,
                          width: box.width * size.width, height: box.height * size.height)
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

        let ring = CGRect(x: target.x - 14, y: target.y - 14, width: 28, height: 28)
        context.stroke(Path(ellipseIn: ring), with: .color(guidance.isAligned ? good : .white), lineWidth: 2)
        // The exact point being aimed (the eyes, the middle of the cup...).
        context.fill(Path(ellipseIn: CGRect(x: from.x - 3, y: from.y - 3, width: 6, height: 6)),
                     with: .color(guidance.isAligned ? good : accent))

        guard !guidance.isAligned else {
            context.fill(Path(ellipseIn: ring.insetBy(dx: 8, dy: 8)), with: .color(good))
            return
        }

        let angle = atan2(target.y - from.y, target.x - from.x)
        let end = CGPoint(x: target.x - cos(angle) * 16, y: target.y - sin(angle) * 16)
        var shaft = Path()
        shaft.move(to: from)
        shaft.addLine(to: end)
        context.stroke(shaft, with: .color(accent), style: StrokeStyle(lineWidth: 2.5, lineCap: .round))

        var head = Path()
        let headLength: CGFloat = 10
        for side in [-1.0, 1.0] {
            head.move(to: end)
            head.addLine(to: CGPoint(x: end.x - cos(angle + side * .pi / 6) * headLength,
                                     y: end.y - sin(angle + side * .pi / 6) * headLength))
        }
        context.stroke(head, with: .color(accent), style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
    }

    // MARK: Levels

    /// A short line that stays parallel to the real horizon. Green when straight.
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
                    .transaction { $0.animation = nil }
            }
        }
        .animation(.linear(duration: 0.1), value: level.roll)
    }

    /// Top-down shots: the dot sits in the ring when the phone is parallel to the table.
    private func bubble(isLevel: Bool) -> some View {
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

    /// "Açı 22° · hedef 35–55°" for scenes that care about the phone's tilt.
    private func pitchReadout(plan: GuidePlan) -> String? {
        guard let goal = plan.angle, level.isAvailable else { return nil }
        let now = Int(level.pitch.rounded())
        let low = Int(goal.range.lowerBound), high = Int(goal.range.upperBound)
        return "Açı \(now)° · hedef \(low)…\(high)°"
    }

    // MARK: Badges

    private enum BadgeStyle { case title, normal, good, warning }

    private func badge(_ text: String, style: BadgeStyle) -> some View {
        let isTitle = style == .title
        let color: Color = switch style {
        case .title: .white.opacity(0.9)
        case .normal: .white
        case .good: good
        case .warning: warn
        }
        return Text(text)
            .font(isTitle ? .system(size: 10, weight: .bold, design: .monospaced) : .system(size: 13, weight: .medium))
            .tracking(isTitle ? 1 : 0)
            .multilineTextAlignment(.center)
            .padding(.horizontal, isTitle ? 8 : 12).padding(.vertical, isTitle ? 3 : 6)
            .background(.black.opacity(0.5), in: Capsule())
            .foregroundStyle(color)
            .padding(.horizontal, 12)
            // No cross-fade: tips change several times a second and
            // overlapping words are unreadable.
            .transaction { $0.animation = nil }
    }

    // MARK: Mapping

    /// The preview aspect-fills the camera image into the view; map an
    /// image-normalized point into view-normalized coordinates.
    private func mapToView(_ p: CGPoint, viewSize: CGSize) -> CGPoint {
        guard imageSize.width > 0, imageSize.height > 0, viewSize.width > 0, viewSize.height > 0 else { return p }
        let scale = max(viewSize.width / imageSize.width, viewSize.height / imageSize.height)
        let shown = CGSize(width: imageSize.width * scale, height: imageSize.height * scale)
        let offset = CGPoint(x: (viewSize.width - shown.width) / 2, y: (viewSize.height - shown.height) / 2)
        return CGPoint(x: (p.x * shown.width + offset.x) / viewSize.width,
                       y: (p.y * shown.height + offset.y) / viewSize.height)
    }
}
