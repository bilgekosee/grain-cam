import Foundation

/// A LUT that is built the first time it is needed, then kept. Building all
/// looks up front made launch take seconds, so only the current look is
/// built at launch and the rest are prepared in the background.
///
/// `peek()` never waits, so the frame path can call it (AGENTS rule 3);
/// `value` waits for the build, for the saved photo.
final class LazyLUT: @unchecked Sendable {
    private let stateLock = NSLock()
    private let buildLock = NSLock()
    private var built: CubeLUT?
    private var isBuilt = false
    private var isQueued = false
    private let make: () -> CubeLUT?

    init(_ make: @escaping () -> CubeLUT?) {
        self.make = make
    }

    /// The LUT, building it on this thread if nobody has yet.
    var value: CubeLUT? {
        if let ready = stateLock.withLock({ isBuilt ? .some(built) : nil }) { return ready }
        return buildLock.withLock {
            // Another thread may have finished while we waited.
            if let ready = stateLock.withLock({ isBuilt ? .some(built) : nil }) { return ready }
            let lut = make()
            stateLock.withLock {
                built = lut
                isBuilt = true
            }
            return lut
        }
    }

    /// The LUT if it is ready. If not, starts building it in the background
    /// and returns nil at once.
    func peek() -> (ready: Bool, lut: CubeLUT?) {
        let state = stateLock.withLock { () -> (Bool, CubeLUT?, Bool) in
            let shouldQueue = !isBuilt && !isQueued
            if shouldQueue { isQueued = true }
            return (isBuilt, built, shouldQueue)
        }
        if state.2 { prepare() }
        return (state.0, state.1)
    }

    /// Builds the LUT on a background queue.
    func prepare() {
        DispatchQueue.global(qos: .userInitiated).async { _ = self.value }
    }
}
