import AVFoundation
import CoreImage
import UIKit

/// Owns the capture session. Sends every preview frame to `onFrame` and
/// returns full-resolution stills from `capturePhoto`.
///
/// When no camera is present (the iOS Simulator) it plays a test pattern
/// instead, so filters can still be developed and checked there.
final class CameraController: NSObject {
    enum StartResult { case camera, simulated, denied }

    var onFrame: ((CIImage) -> Void)?

    private let session = AVCaptureSession()
    private let sessionQueue = DispatchQueue(label: "graincam.session")
    private let videoQueue = DispatchQueue(label: "graincam.video", qos: .userInteractive)
    private let videoOutput = AVCaptureVideoDataOutput()
    private let photoOutput = AVCapturePhotoOutput()
    private var input: AVCaptureDeviceInput?
    private var position: AVCaptureDevice.Position = .back
    private var photoCompletion: ((CIImage?) -> Void)?
    private var simulatedTimer: DispatchSourceTimer?

    // MARK: Start / stop

    func start(completion: @escaping (StartResult) -> Void) {
        guard AVCaptureDevice.default(for: .video) != nil else {
            startSimulatedFeed()
            DispatchQueue.main.async { completion(.simulated) }
            return
        }

        AVCaptureDevice.requestAccess(for: .video) { [weak self] granted in
            guard let self else { return }
            guard granted else {
                DispatchQueue.main.async { completion(.denied) }
                return
            }
            self.sessionQueue.async {
                self.configureSession()
                self.session.startRunning()
                DispatchQueue.main.async { completion(.camera) }
            }
        }
    }

    func stop() {
        simulatedTimer?.cancel()
        simulatedTimer = nil
        sessionQueue.async { [session] in
            if session.isRunning { session.stopRunning() }
        }
    }

    func switchCamera() {
        guard simulatedTimer == nil else { return }
        sessionQueue.async {
            let newPosition: AVCaptureDevice.Position = self.position == .back ? .front : .back
            guard let newInput = self.makeInput(for: newPosition) else { return }

            self.session.beginConfiguration()
            let oldInput = self.input
            if let oldInput { self.session.removeInput(oldInput) }
            if self.session.canAddInput(newInput) {
                self.session.addInput(newInput)
                self.input = newInput
                self.position = newPosition
            } else if let oldInput {
                // Keep the camera we had rather than end up with none.
                self.session.addInput(oldInput)
            }
            self.updateMaxPhotoDimensions()
            self.applyConnectionSettings()
            self.session.commitConfiguration()
        }
    }

    // MARK: Capture

    /// Returns the unfiltered full-resolution photo, upright.
    func capturePhoto(completion: @escaping (CIImage?) -> Void) {
        if simulatedTimer != nil {
            let big = TestPattern.image.transformed(by: CGAffineTransform(scaleX: 3, y: 3))
            DispatchQueue.main.async { completion(big) }
            return
        }
        sessionQueue.async {
            self.photoCompletion = completion
            let settings = AVCapturePhotoSettings()
            settings.maxPhotoDimensions = self.photoOutput.maxPhotoDimensions
            settings.photoQualityPrioritization = .quality
            self.photoOutput.capturePhoto(with: settings, delegate: self)
        }
    }

    // MARK: Session setup (sessionQueue only)

    private func configureSession() {
        session.beginConfiguration()
        session.sessionPreset = .photo

        if let newInput = makeInput(for: position), session.canAddInput(newInput) {
            session.addInput(newInput)
            input = newInput
        }

        videoOutput.videoSettings = [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA
        ]
        videoOutput.alwaysDiscardsLateVideoFrames = true
        videoOutput.setSampleBufferDelegate(self, queue: videoQueue)
        if session.canAddOutput(videoOutput) { session.addOutput(videoOutput) }

        if session.canAddOutput(photoOutput) {
            session.addOutput(photoOutput)
            photoOutput.maxPhotoQualityPrioritization = .quality
        }

        updateMaxPhotoDimensions()
        applyConnectionSettings()
        session.commitConfiguration()

        // A call, Control Center or another camera app can stop the session
        // mid-capture; the photo callback then never comes, so fail it here.
        for name in [AVCaptureSession.wasInterruptedNotification, AVCaptureSession.runtimeErrorNotification] {
            NotificationCenter.default.addObserver(forName: name, object: session, queue: nil) { [weak self] _ in
                self?.sessionQueue.async { self?.finishCapture(with: nil) }
            }
        }
    }

    private func makeInput(for position: AVCaptureDevice.Position) -> AVCaptureDeviceInput? {
        guard let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: position)
        else { return nil }
        return try? AVCaptureDeviceInput(device: device)
    }

    /// Only valid once the photo output is in the session and has a camera;
    /// setting it earlier raises an exception.
    private func updateMaxPhotoDimensions() {
        guard
            session.outputs.contains(photoOutput),
            let largest = input?.device.activeFormat.supportedMaxPhotoDimensions.last
        else { return }
        photoOutput.maxPhotoDimensions = largest
    }

    /// Hands the result to whoever pressed the shutter, once. sessionQueue only.
    private func finishCapture(with image: CIImage?) {
        guard let completion = photoCompletion else { return }
        photoCompletion = nil
        DispatchQueue.main.async { completion(image) }
    }

    /// Portrait orientation, and a mirrored selfie camera.
    private func applyConnectionSettings() {
        let mirrored = position == .front
        for connection in [videoOutput.connection(with: .video), photoOutput.connection(with: .video)] {
            guard let connection else { continue }
            if connection.isVideoRotationAngleSupported(90) { connection.videoRotationAngle = 90 }
            if connection.isVideoMirroringSupported {
                connection.automaticallyAdjustsVideoMirroring = false
                connection.isVideoMirrored = mirrored
            }
        }
    }

    // MARK: Simulator feed

    private func startSimulatedFeed() {
        let timer = DispatchSource.makeTimerSource(queue: videoQueue)
        timer.schedule(deadline: .now(), repeating: .milliseconds(33))
        timer.setEventHandler { [weak self] in
            self?.onFrame?(TestPattern.image)
        }
        timer.resume()
        simulatedTimer = timer
    }
}

extension CameraController: AVCaptureVideoDataOutputSampleBufferDelegate {
    func captureOutput(_ output: AVCaptureOutput,
                       didOutput sampleBuffer: CMSampleBuffer,
                       from connection: AVCaptureConnection) {
        guard let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        onFrame?(CIImage(cvPixelBuffer: pixelBuffer))
    }
}

extension CameraController: AVCapturePhotoCaptureDelegate {
    func photoOutput(_ output: AVCapturePhotoOutput,
                     didFinishProcessingPhoto photo: AVCapturePhoto,
                     error: Error?) {
        var image: CIImage?
        if error == nil, let data = photo.fileDataRepresentation() {
            image = CIImage(data: data, options: [.applyOrientationProperty: true])
        }
        sessionQueue.async { self.finishCapture(with: image) }
    }
}
