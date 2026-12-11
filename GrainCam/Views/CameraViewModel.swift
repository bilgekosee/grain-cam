import Combine
import CoreImage
import SwiftUI

@MainActor
final class CameraViewModel: ObservableObject {
    enum Status { case starting, live, simulated, denied }

    @Published var status: Status = .starting
    @Published var presetIndex = 0 {
        didSet {
            pipeline.preset = presets[presetIndex]
            settings.lastPresetID = presets[presetIndex].id
        }
    }
    @Published var isSaving = false
    @Published var message: String?

    @Published var guideIndex = 0 {
        didSet { settings.lastGuideIndex = guideIndex }
    }
    @Published private(set) var reading = SceneReading()
    @Published private(set) var analyzedSize: CGSize = .zero

    let presets = FilmPreset.all
    let guideModes = GuideMode.all
    let renderer = PreviewRenderer()
    let level = LevelMonitor()
    let settings: AppSettings
    private let camera = CameraController()
    private let analyzer = SceneAnalyzer()
    private let pipeline: FilterPipeline

    var preset: FilmPreset { presets[presetIndex] }

    var guideMode: GuideMode { guideModes[guideIndex] }

    /// Capturing without a running camera raises an exception in AVFoundation.
    var canShoot: Bool { (status == .live || status == .simulated) && !isSaving }

    private var observers: Set<AnyCancellable> = []

    init() {
        let settings = AppSettings()
        self.settings = settings
        var startPreset = 0
        var startGuide = 0
        if settings.remembersChoices {
            startPreset = FilmPreset.all.firstIndex { $0.id == settings.lastPresetID } ?? 0
            startGuide = GuideMode.all.indices.contains(settings.lastGuideIndex) ? settings.lastGuideIndex : 0
        }
        pipeline = FilterPipeline(preset: FilmPreset.all[startPreset], grainScale: settings.grain.scale)
        FilmPreset.prepareAll(startingWith: startPreset)
        presetIndex = startPreset
        guideIndex = startGuide
        // Keep the live pipeline's grain in step with the setting.
        settings.$grain.sink { [pipeline] level in pipeline.grainScale = level.scale }.store(in: &observers)
        // Views read settings through the model, so pass its changes on.
        settings.objectWillChange.sink { [weak self] in self?.objectWillChange.send() }.store(in: &observers)
        renderer.filter = { [pipeline] in pipeline.apply(to: $0) }
        camera.onFrame = { [renderer, analyzer] image in
            renderer.update(image)
            analyzer.process(image)
        }
        analyzer.onResult = { [weak self] reading, size in
            self?.reading = reading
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
        let look = FilterPipeline(preset: preset, grainScale: settings.grain.scale, waitsForLUT: true)
        let keepOriginal = settings.savesOriginal
        let context = renderer.ciContext

        camera.capturePhoto { [weak self] photo in
            guard let self else { return }
            guard let photo else {
                self.finish("Fotoğraf çekilemedi.")
                return
            }
            Task {
                do {
                    // The filtered photo first, so a failed extra copy never costs the shot.
                    try await PhotoSaver.save(look.apply(to: photo), context: context)
                    if keepOriginal { try await PhotoSaver.save(photo, context: context) }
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
