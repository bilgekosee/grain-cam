import CoreMotion
import SwiftUI

/// Reads the phone's tilt from the motion sensors: how far it leans left or
/// right while held upright, and how level it is when held flat over a table.
@MainActor
final class LevelMonitor: ObservableObject {
    /// Degrees. Positive when the top of the phone leans right (clockwise).
    @Published private(set) var roll: Double = 0
    /// Degrees the camera points down: 0 = straight ahead, 90 = straight
    /// down at a table, negative = pointing up (at a building, the sky).
    @Published private(set) var pitch: Double = 0
    /// True while the camera points (nearly) straight down.
    @Published private(set) var isFlat = false
    /// For the flat bubble level: where the bubble sits, -1...1 on each axis,
    /// in screen directions (x right, y down). (0, 0) is level.
    @Published private(set) var bubble: CGPoint = .zero
    /// False in the Simulator and on devices without motion sensors.
    @Published private(set) var isAvailable = false

    private let manager = CMMotionManager()

    func start() {
        guard manager.isDeviceMotionAvailable, !manager.isDeviceMotionActive else { return }
        isAvailable = true
        manager.deviceMotionUpdateInterval = 1.0 / 30
        manager.startDeviceMotionUpdates(to: .main) { [weak self] motion, _ in
            guard let gravity = motion?.gravity else { return }
            MainActor.assumeIsolated { self?.update(gravity) }
        }
    }

    func stop() {
        manager.stopDeviceMotionUpdates()
    }

    private func update(_ g: CMAcceleration) {
        // The screen faces +z; with the screen up (camera down) gravity is -z.
        pitch = asin(max(-1, min(1, -g.z))) * 180 / .pi

        // Hysteresis so the mode does not flicker around the threshold.
        if isFlat ? pitch < 55 : pitch > 65 { isFlat.toggle() }

        // Upright portrait has gravity (0, -1, 0); leaning the top right
        // pushes gravity towards +x.
        roll = atan2(g.x, -g.y) * 180 / .pi

        // A spirit-level bubble floats to the high side, away from gravity.
        // Device y points up the screen, so flip it for screen coordinates.
        let scale = 1 / 0.25
        bubble = CGPoint(x: max(-1, min(1, -g.x * scale)),
                         y: max(-1, min(1, g.y * scale)))
    }
}
