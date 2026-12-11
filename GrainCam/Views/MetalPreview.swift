import CoreImage
import MetalKit
import SwiftUI

/// Draws the newest camera frame, run through `filter`, into a Metal view.
final class PreviewRenderer: NSObject, MTKViewDelegate {
    let device: MTLDevice
    /// Shared with photo export so both use the same GPU context.
    let ciContext: CIContext
    var filter: (CIImage) -> CIImage = { $0 }

    private let queue: MTLCommandQueue
    private let lock = NSLock()
    private var latest: CIImage?
    private let colorSpace = CGColorSpaceCreateDeviceRGB()

    override init() {
        let device = MTLCreateSystemDefaultDevice()!
        self.device = device
        self.queue = device.makeCommandQueue()!
        self.ciContext = CIContext(mtlDevice: device, options: [.cacheIntermediates: false])
        super.init()
    }

    func update(_ image: CIImage) {
        lock.withLock { latest = image }
    }

    func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}

    func draw(in view: MTKView) {
        guard
            let image = lock.withLock({ latest }),
            let drawable = view.currentDrawable,
            let commandBuffer = queue.makeCommandBuffer()
        else { return }

        let target = view.drawableSize
        let filtered = filter(image)

        // Aspect-fill the frame into the view, centred.
        let src = filtered.extent
        let scale = max(target.width / src.width, target.height / src.height)
        let scaled = filtered.transformed(by: CGAffineTransform(scaleX: scale, y: scale))
        let dx = (target.width - scaled.extent.width) / 2 - scaled.extent.minX
        let dy = (target.height - scaled.extent.height) / 2 - scaled.extent.minY
        let placed = scaled.transformed(by: CGAffineTransform(translationX: dx, y: dy))

        let destination = CIRenderDestination(
            width: Int(target.width),
            height: Int(target.height),
            pixelFormat: view.colorPixelFormat,
            commandBuffer: commandBuffer,
            mtlTextureProvider: { drawable.texture })
        destination.isFlipped = true
        _ = try? ciContext.startTask(toRender: placed, to: destination)

        commandBuffer.present(drawable)
        commandBuffer.commit()
    }
}

struct MetalPreview: UIViewRepresentable {
    let renderer: PreviewRenderer

    func makeUIView(context: Context) -> MTKView {
        let view = MTKView(frame: .zero, device: renderer.device)
        view.delegate = renderer
        view.framebufferOnly = false
        view.colorPixelFormat = .bgra8Unorm
        view.preferredFramesPerSecond = 30
        view.isPaused = false
        view.enableSetNeedsDisplay = false
        view.backgroundColor = .black
        return view
    }

    func updateUIView(_ uiView: MTKView, context: Context) {}
}
