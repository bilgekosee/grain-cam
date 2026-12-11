import CoreImage
import Vision

/// What Vision sees in one frame. Positions are normalized to the image:
/// 0...1, origin top-left, y down.
struct SceneReading: Equatable {
    struct Face: Equatable {
        var box: CGRect
        /// Height of the eyes.
        var eyeLineY: CGFloat
        /// How far the face is turned: negative = looking left in the frame,
        /// positive = looking right, around 0 = facing the camera.
        var turn: CGFloat

        /// -1 looking left, 1 looking right, 0 facing the camera.
        var facing: Int { turn > 0.18 ? 1 : (turn < -0.18 ? -1 : 0) }
    }

    var kind: SceneKind = .general
    var face: Face?
    /// The whole person, head to feet (or as much as is in frame).
    var body: CGRect?
    /// The most eye-catching object, when it is not the whole frame.
    var object: CGRect?
    /// The sky is a big, nice part of the scene.
    var skyHeavy = false
    /// Outdoors with a landscape behind.
    var outdoors = false

    /// The same reading with every position passed through `map`.
    func mapped(_ map: (CGPoint) -> CGPoint) -> SceneReading {
        func rect(_ r: CGRect) -> CGRect {
            let a = map(r.origin), b = map(CGPoint(x: r.maxX, y: r.maxY))
            return CGRect(x: a.x, y: a.y, width: b.x - a.x, height: b.y - a.y)
        }
        var copy = self
        copy.face = face.map {
            Face(box: rect($0.box), eyeLineY: map(CGPoint(x: 0, y: $0.eyeLineY)).y, turn: $0.turn)
        }
        copy.body = body.map(rect)
        copy.object = object.map(rect)
        return copy
    }
}

/// Finds people, the main object and the kind of scene with Vision. Runs on
/// its own queue a few times a second and drops frames while busy, so the
/// camera and preview never wait for it (AGENTS.md rule 10).
final class SceneAnalyzer {
    /// Called on the main thread with the reading and the size of the image.
    var onResult: ((SceneReading, CGSize) -> Void)?

    private let queue = DispatchQueue(label: "graincam.vision", qos: .userInitiated)
    private let lock = NSLock()
    private var busy = false
    private var lastRun: CFAbsoluteTime = 0
    private let interval: CFAbsoluteTime = 0.12

    // Everything below is used on `queue` only.
    private let faceRequest = VNDetectFaceLandmarksRequest()
    private let bodyRequest: VNDetectHumanRectanglesRequest = {
        let request = VNDetectHumanRectanglesRequest()
        request.upperBodyOnly = false
        return request
    }()
    private let saliencyRequest = VNGenerateObjectnessBasedSaliencyImageRequest()
    private let classifyRequest = VNClassifyImageRequest()

    private var runCount = 0
    /// Smoothed classifier confidence per scene kind.
    private var scores: [SceneKind: Double] = [:]
    private var skyScore = 0.0
    private var outdoorScore = 0.0
    /// Scene kind from the classifier alone, changed with hysteresis.
    private var classifiedKind: SceneKind = .general
    private var previous = SceneReading()
    /// Runs in a row with a person seen (positive) or missing (negative).
    private var personStreak = 0
    private var showsPerson = false
    private var showsPortrait = false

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

        runCount += 1
        let handler = VNImageRequestHandler(ciImage: image, options: [:])
        // One request at a time: if one is unavailable (some are in the
        // Simulator) the others still run.
        for request in [faceRequest, bodyRequest, saliencyRequest] as [VNRequest] {
            try? handler.perform([request])
        }
        // The scene changes slowly; classifying ~2× a second is plenty.
        if runCount % 4 == 1, (try? handler.perform([classifyRequest])) != nil {
            updateScores(classifyRequest.results ?? [])
        }

        var reading = SceneReading()
        if let face = faceRequest.results?.max(by: { $0.boundingBox.area < $1.boundingBox.area }),
           face.boundingBox.area > 0.002 {
            reading.face = Self.face(from: face)
        }
        if let body = bodyRequest.results?.max(by: { $0.boundingBox.area < $1.boundingBox.area }),
           body.boundingBox.area > 0.01 {
            reading.body = Self.flip(body.boundingBox)
        }
        if let object = saliencyRequest.results?.first?.salientObjects?
            .max(by: { $0.boundingBox.area < $1.boundingBox.area }),
           object.boundingBox.area < 0.6 {
            // A "salient" region covering most of the frame is not a subject.
            reading.object = Self.flip(object.boundingBox)
        }
        reading.skyHeavy = skyScore > 0.35
        reading.outdoors = outdoorScore > 0.3 || (scores[.landscape] ?? 0) > 0.3
        reading.kind = kind(for: reading)

        reading = smooth(reading)
        previous = reading
        let size = image.extent.size
        DispatchQueue.main.async { [weak self] in self?.onResult?(reading, size) }
    }

    // MARK: Scene kind

    /// People win over the classifier: a big face is a portrait, any person
    /// is a person shot. Otherwise the classifier decides. A person has to be
    /// seen (or gone) for a few runs in a row, and portrait has separate
    /// enter and exit sizes, so a flickering detection does not swap the
    /// whole guide several times a second.
    private func kind(for reading: SceneReading) -> SceneKind {
        let seen = reading.face != nil || reading.body != nil
        personStreak = seen ? max(1, personStreak + 1) : min(-1, personStreak - 1)
        if !showsPerson, personStreak >= 3 { showsPerson = true }
        if showsPerson, personStreak <= -4 { showsPerson = false }

        if let face = reading.face {
            let area = face.box.area
            if showsPortrait ? area < 0.011 : area > 0.018 { showsPortrait.toggle() }
        }
        if showsPerson { return showsPortrait ? .portrait : .person }
        return classifiedKind
    }

    private func updateScores(_ results: [VNClassificationObservation]) {
        var raw: [SceneKind: Double] = [:]
        var sky = 0.0, outdoor = 0.0
        for observation in results where observation.confidence > 0.05 {
            let confidence = Double(observation.confidence)
            if let kind = SceneKind.byLabel[observation.identifier] {
                raw[kind] = max(raw[kind] ?? 0, confidence)
            }
            if observation.identifier == "sky" || observation.identifier == "blue_sky" { sky = max(sky, confidence) }
            if observation.identifier == "outdoor" { outdoor = confidence }
        }

        let k = 0.4
        for kind in SceneKind.labels.keys {
            scores[kind] = (scores[kind] ?? 0) * (1 - k) + (raw[kind] ?? 0) * k
        }
        skyScore = skyScore * (1 - k) + sky * k
        outdoorScore = outdoorScore * (1 - k) + outdoor * k

        // Switch only on a clear lead, so the mode does not flicker.
        let current = scores[classifiedKind] ?? 0
        if let best = scores.max(by: { $0.value < $1.value }),
           best.value > 0.3, best.key != classifiedKind, best.value > current + 0.1 {
            classifiedKind = best.key
        } else if current < 0.2 {
            classifiedKind = .general
        }
    }

    // MARK: Faces

    /// Eye line from the eye landmarks, and which way the face is turned
    /// from where the nose sits between the eyes.
    private static func face(from observation: VNFaceObservation) -> SceneReading.Face {
        let box = flip(observation.boundingBox)
        guard
            let landmarks = observation.landmarks,
            let leftEye = landmarks.leftEye?.normalizedPoints.average,
            let rightEye = landmarks.rightEye?.normalizedPoints.average,
            let nose = landmarks.nose?.normalizedPoints.average
        else {
            return SceneReading.Face(box: box, eyeLineY: box.minY + box.height * 0.4, turn: 0)
        }
        // Landmark points are relative to the face box, origin bottom-left.
        let eyeY = observation.boundingBox.minY + (leftEye.y + rightEye.y) / 2 * observation.boundingBox.height
        let eyesMid = (leftEye.x + rightEye.x) / 2
        let eyeGap = max(abs(leftEye.x - rightEye.x), 0.01)
        return SceneReading.Face(box: box, eyeLineY: 1 - eyeY, turn: (nose.x - eyesMid) / eyeGap)
    }

    // MARK: Smoothing

    /// Eases every box towards the new detection so the guide does not
    /// jitter; a jump of more than a quarter frame moves at once.
    private func smooth(_ new: SceneReading) -> SceneReading {
        var out = new
        out.body = ease(previous.body, new.body)
        out.object = ease(previous.object, new.object)
        // After a jump (another person, a fast pan) take the new face as is,
        // so the eye line does not lag behind the box.
        if let face = new.face, let old = previous.face,
           hypot(old.box.midX - face.box.midX, old.box.midY - face.box.midY) < 0.25,
           let box = ease(old.box, face.box) {
            let k: CGFloat = 0.45
            out.face = SceneReading.Face(box: box,
                                         eyeLineY: old.eyeLineY + (face.eyeLineY - old.eyeLineY) * k,
                                         turn: old.turn + (face.turn - old.turn) * k)
        }
        return out
    }

    private func ease(_ old: CGRect?, _ new: CGRect?) -> CGRect? {
        guard let new else { return nil }
        guard let old,
              hypot(old.midX - new.midX, old.midY - new.midY) < 0.25
        else { return new }
        let k: CGFloat = 0.45
        return CGRect(x: old.minX + (new.minX - old.minX) * k,
                      y: old.minY + (new.minY - old.minY) * k,
                      width: old.width + (new.width - old.width) * k,
                      height: old.height + (new.height - old.height) * k)
    }

    /// Vision boxes have their origin bottom-left; flip to top-left.
    private static func flip(_ box: CGRect) -> CGRect {
        CGRect(x: box.minX, y: 1 - box.maxY, width: box.width, height: box.height)
    }
}

private extension CGRect {
    var area: CGFloat { width * height }
}

private extension Array where Element == CGPoint {
    var average: CGPoint? {
        guard !isEmpty else { return nil }
        let sum = reduce(CGPoint.zero) { CGPoint(x: $0.x + $1.x, y: $0.y + $1.y) }
        return CGPoint(x: sum.x / CGFloat(count), y: sum.y / CGFloat(count))
    }
}
