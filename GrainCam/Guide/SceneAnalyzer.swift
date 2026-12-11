import CoreImage
import Vision

/// The main thing in the frame, in normalized image coordinates
/// (0...1, origin top-left, y down).
struct SceneSubject: Equatable {
    var center: CGPoint
    var box: CGRect
    var isFace: Bool
}

/// Finds the main subject (a face first, else the most eye-catching object)
/// with Vision. Runs on its own queue a few times a second and drops frames
/// while busy, so the camera and preview never wait for it.
final class SceneAnalyzer {
    /// Called on the main thread with the subject (nil if none) and the
    /// size of the image it was found in.
    var onResult: ((SceneSubject?, CGSize) -> Void)?

    private let queue = DispatchQueue(label: "graincam.vision", qos: .userInitiated)
    private let lock = NSLock()
    private var busy = false
    private var lastRun: CFAbsoluteTime = 0
    private let interval: CFAbsoluteTime = 0.12

    // queue only
    private let faceRequest = VNDetectFaceRectanglesRequest()
    private let saliencyRequest = VNGenerateObjectnessBasedSaliencyImageRequest()
    private var smoothed: SceneSubject?

    /// Safe to call for every frame from any thread; most calls return at once.
    func process(_ image: CIImage) {
        let now = CFAbsoluteTimeGetCurrent()
        let run = lock.withLock { () -> Bool in
            guard !busy, now - lastRun >= interval else { return false }
            busy = true
            lastRun = now
            return true
        }
        guard run else { return }
        queue.async { [weak self] in self?.analyze(image) }
    }

    private func analyze(_ image: CIImage) {
        defer { lock.withLock { busy = false } }

        let handler = VNImageRequestHandler(ciImage: image, options: [:])
        try? handler.perform([faceRequest, saliencyRequest])

        var found: SceneSubject?
        if let face = faceRequest.results?.max(by: { $0.boundingBox.area < $1.boundingBox.area }),
           face.boundingBox.area > 0.002 {
            found = Self.subject(from: face.boundingBox, isFace: true)
        } else if let object = saliencyRequest.results?.first?.salientObjects?
                    .max(by: { $0.boundingBox.area < $1.boundingBox.area }),
                  object.boundingBox.area < 0.6 {
            // A "salient" region covering most of the frame is not a subject.
            found = Self.subject(from: object.boundingBox, isFace: false)
        }

        let result = smooth(found)
        let size = image.extent.size
        DispatchQueue.main.async { [weak self] in self?.onResult?(result, size) }
    }

    /// Eases the subject towards each new detection so the guide does not jitter.
    /// A big jump or a change of kind (face/object) moves it at once.
    private func smooth(_ new: SceneSubject?) -> SceneSubject? {
        guard let new else {
            smoothed = nil
            return nil
        }
        guard let old = smoothed, old.isFace == new.isFace,
              old.center.distance(to: new.center) < 0.25
        else {
            smoothed = new
            return new
        }
        let k: CGFloat = 0.45
        let center = CGPoint(x: old.center.x + (new.center.x - old.center.x) * k,
                             y: old.center.y + (new.center.y - old.center.y) * k)
        let box = new.box.offsetBy(dx: center.x - new.center.x, dy: center.y - new.center.y)
        let eased = SceneSubject(center: center, box: box, isFace: new.isFace)
        smoothed = eased
        return eased
    }

    /// Vision boxes have their origin bottom-left; flip to top-left.
    private static func subject(from box: CGRect, isFace: Bool) -> SceneSubject {
        let flipped = CGRect(x: box.minX, y: 1 - box.maxY, width: box.width, height: box.height)
        return SceneSubject(center: CGPoint(x: flipped.midX, y: flipped.midY), box: flipped, isFace: isFace)
    }
}

private extension CGRect {
    var area: CGFloat { width * height }
}
