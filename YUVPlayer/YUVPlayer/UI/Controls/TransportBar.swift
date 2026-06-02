import SwiftUI

struct TransportBar: View {
    @Environment(PlayerViewModel.self) private var viewModel

    var body: some View {
        @Bindable var vm = viewModel

        HStack(spacing: 12) {
            Button(action: { viewModel.prevFrame() }) {
                Image(systemName: "backward.frame")
            }
            .help("Previous Frame (←)")

            Button(action: { viewModel.togglePlayback() }) {
                Image(systemName: viewModel.isPlaying ? "pause.fill" : "play.fill")
            }
            .help("Play/Pause (Space)")

            Button(action: { viewModel.nextFrame() }) {
                Image(systemName: "forward.frame")
            }
            .help("Next Frame (→)")

            Slider(
                value: Binding(
                    get: { Double(viewModel.currentFrame) },
                    set: { viewModel.seekTo(frame: Int($0)) }
                ),
                in: 0...max(1, Double(viewModel.totalFrames - 1)),
                step: 1
            )

            Text("\(viewModel.currentFrame + 1) / \(viewModel.totalFrames)")
                .font(.system(.body, design: .monospaced))
                .frame(minWidth: 100)

            Divider()
                .frame(height: 20)

            Button(action: { viewModel.fitToView() }) {
                Image(systemName: "arrow.up.left.and.arrow.down.right")
            }
            .help("Fit to Window (⌘0)")

            Button(action: { viewModel.actualSize() }) {
                Text("1:1")
                    .font(.system(.caption, design: .monospaced).bold())
            }
            .help("Actual Size (⌘1)")

            Button(action: { viewModel.rotateRight() }) {
                Image(systemName: "rotate.right")
            }
            .help("Rotate Right (⌘⌥R)")

            Toggle(isOn: Binding(
                get: { viewModel.flipHorizontal },
                set: { _ in viewModel.toggleFlipHorizontal() }
            )) {
                Image(systemName: "arrow.left.and.right.righttriangle.left.righttriangle.right")
            }
            .toggleStyle(.button)
            .help("Flip Horizontal (⌘⌥F)")

            Toggle(isOn: Binding(
                get: { viewModel.loopPlayback },
                set: { viewModel.loopPlayback = $0 }
            )) {
                Image(systemName: "repeat")
            }
            .toggleStyle(.button)
            .help("Loop Playback (⌘L)")
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
    }
}
