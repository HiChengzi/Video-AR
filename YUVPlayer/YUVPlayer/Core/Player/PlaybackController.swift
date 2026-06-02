import Foundation
import Combine

final class PlaybackController: @unchecked Sendable {
    var frameRate: Double = 30.0
    var onAdvanceFrame: (() -> Void)?

    private var timer: Timer?
    private(set) var isPlaying: Bool = false

    func play() {
        guard !isPlaying else { return }
        isPlaying = true
        let interval = 1.0 / frameRate
        timer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
            self?.onAdvanceFrame?()
        }
    }

    func pause() {
        isPlaying = false
        timer?.invalidate()
        timer = nil
    }

    func toggle() {
        if isPlaying { pause() } else { play() }
    }

    func updateFrameRate(_ fps: Double) {
        frameRate = fps
        if isPlaying {
            pause()
            play()
        }
    }
}
