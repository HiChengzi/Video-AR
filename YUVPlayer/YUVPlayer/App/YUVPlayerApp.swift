import SwiftUI

extension Bundle {
    var appVersion: String {
        let version = infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.0"
        let build = infoDictionary?["CFBundleVersion"] as? String ?? "0"
        return "\(version).\(build)"
    }
}

@main
struct YUVPlayerApp: App {
    @State private var viewModel = PlayerViewModel()

    init() {
        NSWindow.allowsAutomaticWindowTabbing = false
    }

    var body: some Scene {
        Window("YUV Player", id: "main") {
            ContentView()
                .environment(viewModel)
        }
        .defaultSize(width: 1200, height: 750)
        .commands {
            CommandGroup(replacing: .saveItem) {}
            CommandGroup(replacing: .undoRedo) {}
            CommandGroup(replacing: .newItem) {
                Button("Open File") {
                    viewModel.showOpenPanel()
                }
                .keyboardShortcut("o", modifiers: .command)

                Button("Close File") {
                    viewModel.closeFile()
                }
                .keyboardShortcut("w", modifiers: .command)
                .disabled(!viewModel.isFileLoaded)

                Divider()

                Menu("Recent Files") {
                    let files = viewModel.recentFiles
                    if files.isEmpty {
                        Text("No Recent Files")
                    } else {
                        ForEach(files, id: \.path) { url in
                            Button(url.lastPathComponent) {
                                viewModel.openFile(url: url)
                            }
                        }
                        Divider()
                        Button("Clear Recent Files") {
                            viewModel.clearRecentFiles()
                        }
                    }
                }
            }

            CommandMenu("Playback") {
                Button("Play / Pause") {
                    viewModel.togglePlayback()
                }
                .keyboardShortcut(.space, modifiers: [])

                Button("Next Frame") {
                    viewModel.nextFrame()
                }
                .keyboardShortcut(.rightArrow, modifiers: [])

                Button("Previous Frame") {
                    viewModel.prevFrame()
                }
                .keyboardShortcut(.leftArrow, modifiers: [])

                Divider()

                Toggle("Loop Playback", isOn: Binding(
                    get: { viewModel.loopPlayback },
                    set: { viewModel.loopPlayback = $0 }
                ))
                .keyboardShortcut("l", modifiers: .command)
            }

            CommandGroup(replacing: .toolbar) {
                Button("Zoom In") {
                    viewModel.zoom(by: 0.25)
                }
                .keyboardShortcut("+", modifiers: .command)

                Button("Zoom Out") {
                    viewModel.zoom(by: -0.2)
                }
                .keyboardShortcut("-", modifiers: .command)

                Divider()

                Button("Fit to Window") {
                    viewModel.fitToView()
                }
                .keyboardShortcut("0", modifiers: .command)

                Button("Actual Size (1:1)") {
                    viewModel.actualSize()
                }
                .keyboardShortcut("1", modifiers: .command)

                Divider()

                Button(action: { viewModel.rotateRight() }) {
                    Label("Rotate Right", systemImage: "rotate.right")
                }
                .keyboardShortcut("r", modifiers: [.command, .option])

                Toggle(isOn: Binding(
                    get: { viewModel.flipHorizontal },
                    set: { _ in viewModel.toggleFlipHorizontal() }
                )) {
                    Label("Flip Horizontal", systemImage: "arrow.left.and.right.righttriangle.left.righttriangle.right")
                }
                .keyboardShortcut("f", modifiers: [.command, .option])
            }

        }
    }
}
