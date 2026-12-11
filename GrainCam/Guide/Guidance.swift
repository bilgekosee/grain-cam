import CoreGraphics

/// Where the subject is, where the plan wants it, and which way to move
/// the phone to get it there.
struct Guidance: Equatable {
    let subject: CGPoint
    let target: CGPoint
    let isAligned: Bool
    let text: String

    /// How close (in frame widths) counts as "on the line". Once aligned,
    /// the subject may drift a little further before it stops counting, so a
    /// hand's tremor does not flip the state (and buzz the phone) repeatedly.
    static let enterTolerance: CGFloat = 0.05
    static let exitTolerance: CGFloat = 0.08

    /// nil when the plan has no subject or nowhere to put it.
    init?(plan: GuidePlan, wasAligned: Bool = false) {
        guard
            let subject = plan.focus,
            let target = plan.target
        else { return nil }
        self.subject = subject
        self.target = target

        let dx = target.x - subject.x
        let dy = target.y - subject.y
        isAligned = hypot(dx, dy) < (wasAligned ? Self.exitTolerance : Self.enterTolerance)

        if isAligned {
            text = "Tam yerinde"
        } else if abs(dx) >= abs(dy) {
            // The subject has to move left in the frame, so the camera turns right.
            text = dx < 0 ? "Kamerayı biraz sağa çevir" : "Kamerayı biraz sola çevir"
        } else {
            // The subject has to move up in the frame, so the camera tilts down.
            text = dy < 0 ? "Kamerayı biraz aşağı eğ" : "Kamerayı biraz yukarı kaldır"
        }
    }
}
