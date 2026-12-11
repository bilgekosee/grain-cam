import CoreImage
import SwiftUI

@MainActor
final class CameraViewModel: ObservableObject {
    enum Status { case starting, live, simulated, denied }

    @Published var status: Status = .starting
    @Published var presetIndex = 0 {
        didSet { pipeline.preset = presets[presetIndex] }
    }
    @Published var isSaving = false
    @Published var message: String?

    @Published var compositionIndex = 0
    @Published private(set) var subject: SceneSubject?
    @Published private(set) var analyzedSize: CGSize = .zero

    let presets = FilmPreset.all
    let compositions = Composition.all
    let renderer = PreviewRenderer()
    let level = LevelMonitor()
    private let camera = CameraController()
    private let analyzer = SceneAnalyzer()
    private let pipeline: FilterPipeline

    var preset: FilmPreset { presets[presetIndex] }

    var selectedComposition: Composition { compositions[compositionIndex] }

    /// Capturing without a running camera raises an exception in AVFoundation.
    var canShoot: Bool { (status == .live || status == .simulated) && !isSaving }

    init() {
        pipeline = FilterPipeline(preset: FilmPreset.all[0])
        renderer.filter = { [pipeline] in pipeline.apply(to: $0) }
        camera.onFrame = { [renderer, analyzer] image in
            renderer.update(image)
            analyzer.process(image)
        }
        analyzer.onResult = { [weak self] subject, size in
            self?.subject = subject
            self?.analyzedSize = size
        }
    }

    func start() {
        level.start()
        camera.start { [weak self] result in
            guard let self else { return }
            switch result {
            case .camera: self.status = .live
            case .simulated: self.status = .simulated
            case .denied: self.status = .denied
            }
        }
    }

    func stop() {
        camera.stop()
        level.stop()
    }

    func switchCamera() { camera.switchCamera() }

    func nextPreset() { presetIndex = (presetIndex + 1) % presets.count }

    func previousPreset() { presetIndex = (presetIndex - 1 + presets.count) % presets.count }

    func capture() {
        guard canShoot else { return }
        isSaving = true
        // Lock in the look that was on screen when the shutter was pressed.
        let look = FilterPipeline(preset: preset)
        let context = renderer.ciContext

        camera.capturePhoto { [weak self] photo in
            guard let self else { return }
            guard let photo else {
                self.finish("Fotoğraf çekilemedi.")
                return
            }
            Task {
                do {
                    try await PhotoSaver.save(look.apply(to: photo), context: context)
                    self.finish("Kaydedildi")
                } catch {
                    self.finish(error.localizedDescription)
                }
            }
        }
    }

    private func finish(_ text: String) {
        isSaving = false
        message = text
        Task {
            try? await Task.sleep(for: .seconds(1.6))
            if message == text { message = nil }
        }
    }
}
