import SwiftUI
import MetalKit

struct MetalCanvasView: NSViewRepresentable {
    let renderer: MetalRenderer
    var onScrollWheel: ((CGFloat) -> Void)?

    func makeNSView(context: Context) -> ScrollableMTKView {
        let view = ScrollableMTKView()
        view.device = renderer.device
        view.delegate = renderer
        view.colorPixelFormat = .bgra8Unorm
        view.clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 1.0)
        view.isPaused = false
        view.enableSetNeedsDisplay = false
        view.preferredFramesPerSecond = 60
        view.layer?.isOpaque = true
        view.onScrollWheel = onScrollWheel
        return view
    }

    func updateNSView(_ nsView: ScrollableMTKView, context: Context) {
        nsView.onScrollWheel = onScrollWheel
    }
}

class ScrollableMTKView: MTKView {
    var onScrollWheel: ((CGFloat) -> Void)?

    override func scrollWheel(with event: NSEvent) {
        let delta = event.scrollingDeltaY
        if event.hasPreciseScrollingDeltas {
            onScrollWheel?(delta * 0.01)
        } else {
            onScrollWheel?(delta * 0.1)
        }
    }
}
