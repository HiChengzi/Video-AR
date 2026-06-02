import SwiftUI
import MetalKit

private extension Int {
    var nonZero: Int? { self != 0 ? self : nil }
}

@Observable
final class PlayerViewModel {
    // MARK: - State

    var currentFrame: Int = 0 {
        didSet { loadCurrentFrame() }
    }
    var totalFrames: Int = 0
    var isPlaying: Bool = false
    var isFileLoaded: Bool = false
    var fileName: String = ""

    var zoomScale: CGFloat = 1.0
    var panOffset: CGSize = .zero
    var pixelInfo: PixelInfo?
    var loopPlayback: Bool = false
    var rotation: Int = 0
    var flipHorizontal: Bool = false

    // MARK: - Format Settings

    var width: Int = UserDefaults.standard.integer(forKey: "lastWidth").nonZero ?? 360
    var height: Int = UserDefaults.standard.integer(forKey: "lastHeight").nonZero ?? 640
    var format: PixelFormat = PixelFormat(rawValue: UserDefaults.standard.string(forKey: "lastFormat") ?? "") ?? .yuv420p
    var frameRate: Double = {
        let v = UserDefaults.standard.double(forKey: "lastFrameRate")
        return v > 0 ? v : 30.0
    }()

    // MARK: - Core

    private(set) var renderer: MetalRenderer?
    private var fileReader: RawFileReader?
    private let playbackController = PlaybackController()
    private var currentFrameData: Data?
    private var fileURL: URL?

    init() {
        renderer = MetalRenderer()
        playbackController.onAdvanceFrame = { [weak self] in
            DispatchQueue.main.async {
                self?.nextFrame()
            }
        }
    }

    // MARK: - File Operations

    func showOpenPanel() {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.allowedContentTypes = [.item]
        panel.message = "Select a raw YUV/RGB file"

        if panel.runModal() == .OK, let url = panel.url {
            openFile(url: url)
        }
    }

    func openFile(url: URL) {
        fileURL = url
        fileName = url.lastPathComponent
        isFileLoaded = true
        addToRecentFiles(url)
        applySettings()
    }

    // MARK: - Recent Files

    var recentFiles: [URL] {
        let paths = UserDefaults.standard.stringArray(forKey: "recentFiles") ?? []
        return paths.compactMap { URL(fileURLWithPath: $0) }
    }

    private func addToRecentFiles(_ url: URL) {
        var paths = UserDefaults.standard.stringArray(forKey: "recentFiles") ?? []
        let path = url.path
        paths.removeAll { $0 == path }
        paths.insert(path, at: 0)
        if paths.count > 7 {
            paths = Array(paths.prefix(7))
        }
        UserDefaults.standard.set(paths, forKey: "recentFiles")
    }

    func clearRecentFiles() {
        UserDefaults.standard.removeObject(forKey: "recentFiles")
    }

    func closeFile() {
        pause()
        renderer?.clearFrame()
        fileReader = nil
        fileURL = nil
        currentFrameData = nil
        fileName = ""
        totalFrames = 0
        currentFrame = 0
        pixelInfo = nil
        isFileLoaded = false
    }

    func applySettings() {
        guard let url = fileURL, width > 0, height > 0 else { return }

        renderer?.clearFrame()
        currentFrameData = nil

        let layout = FrameLayout(width: width, height: height, format: format)
        guard let reader = RawFileReader(url: url, layout: layout) else {
            totalFrames = 0
            return
        }

        fileReader = reader
        totalFrames = reader.frameCount
        isFileLoaded = true
        playbackController.updateFrameRate(frameRate)
        updateRendererTransform()
        currentFrame = 0
        loadCurrentFrame()
        saveSettings()
    }

    private func saveSettings() {
        UserDefaults.standard.set(width, forKey: "lastWidth")
        UserDefaults.standard.set(height, forKey: "lastHeight")
        UserDefaults.standard.set(format.rawValue, forKey: "lastFormat")
        UserDefaults.standard.set(frameRate, forKey: "lastFrameRate")
    }

    // MARK: - Playback

    func play() {
        playbackController.play()
        isPlaying = true
    }

    func pause() {
        playbackController.pause()
        isPlaying = false
    }

    func togglePlayback() {
        if isPlaying { pause() } else { play() }
    }

    func nextFrame() {
        guard totalFrames > 0 else { return }
        if currentFrame < totalFrames - 1 {
            currentFrame += 1
        } else if loopPlayback {
            currentFrame = 0
        } else {
            pause()
        }
    }

    func prevFrame() {
        guard totalFrames > 0 else { return }
        if currentFrame > 0 {
            currentFrame -= 1
        } else {
            currentFrame = totalFrames - 1
        }
    }

    func seekTo(frame: Int) {
        currentFrame = max(0, min(frame, totalFrames - 1))
    }

    // MARK: - Zoom & Pan

    func zoom(by delta: CGFloat) {
        zoomScale = max(0.1, min(50.0, zoomScale * (1.0 + delta)))
        updateRendererTransform()
    }

    func pan(by delta: CGSize) {
        panOffset.width += delta.width
        panOffset.height -= delta.height
        updateRendererTransform()
    }

    func rotateRight() {
        rotation = (rotation + 90) % 360
        renderer?.rotation = rotation
    }

    func toggleFlipHorizontal() {
        flipHorizontal.toggle()
        renderer?.flipHorizontal = flipHorizontal
    }

    func fitToView() {
        zoomScale = 1.0
        panOffset = .zero
        updateRendererTransform()
    }

    func actualSize() {
        zoomScale = CGFloat(width) / 400.0
        panOffset = .zero
        updateRendererTransform()
    }

    // MARK: - Pixel Inspection

    func inspectPixel(viewPoint: CGPoint, viewSize: CGSize) {
        guard viewSize.width > 0, viewSize.height > 0, width > 0, height > 0 else {
            pixelInfo = nil
            return
        }
        guard let data = currentFrameData else {
            pixelInfo = nil
            return
        }

        let imagePoint = viewToImageCoordinate(viewPoint: viewPoint, viewSize: viewSize)
        guard imagePoint.x.isFinite, imagePoint.y.isFinite else {
            pixelInfo = nil
            return
        }
        let ix = Int(imagePoint.x)
        let iy = Int(imagePoint.y)
        guard ix >= 0, ix < width, iy >= 0, iy < height else {
            pixelInfo = nil
            return
        }

        let layout = FrameLayout(width: width, height: height, format: format)
        let inspector = PixelInspector(layout: layout)
        pixelInfo = inspector.inspect(frameData: data, atX: ix, atY: iy)
    }

    func clearPixelInfo() {
        pixelInfo = nil
    }

    // MARK: - Private

    private func loadCurrentFrame() {
        guard let reader = fileReader else { return }
        guard let data = reader.frame(at: currentFrame) else { return }

        currentFrameData = data
        let layout = FrameLayout(width: width, height: height, format: format)
        renderer?.uploadFrame(data: data, layout: layout)
    }

    private func updateRendererTransform() {
        renderer?.zoomScale = Float(zoomScale)
        renderer?.panX = Float(panOffset.width) / 300.0
        renderer?.panY = Float(panOffset.height) / 300.0
    }

    private func viewToImageCoordinate(viewPoint: CGPoint, viewSize: CGSize) -> CGPoint {
        let viewAspect = viewSize.width / viewSize.height
        let imageAspect = CGFloat(width) / CGFloat(height)

        var displayWidth: CGFloat
        var displayHeight: CGFloat

        if imageAspect > viewAspect {
            displayWidth = viewSize.width * zoomScale
            displayHeight = displayWidth / imageAspect
        } else {
            displayHeight = viewSize.height * zoomScale
            displayWidth = displayHeight * imageAspect
        }

        let offsetX = (viewSize.width - displayWidth) / 2.0 + panOffset.width
        let offsetY = (viewSize.height - displayHeight) / 2.0 + panOffset.height

        let relX = (viewPoint.x - offsetX) / displayWidth
        let relY = (viewPoint.y - offsetY) / displayHeight

        let imgX = relX * CGFloat(width)
        let imgY = relY * CGFloat(height)

        return CGPoint(x: imgX, y: imgY)
    }
}
