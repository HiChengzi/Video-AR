import SwiftUI

struct ContentView: View {
    @Environment(PlayerViewModel.self) private var viewModel
    @State private var canvasSize: CGSize = .zero
    @State private var lastDragTranslation: CGSize = .zero
    @State private var showSidePanel: Bool = true

    var body: some View {
        HSplitView {
            // Left: Canvas + Transport
            VStack(spacing: 0) {
                ZStack {
                    if viewModel.isFileLoaded {
                        canvasArea

                        if viewModel.pixelInfo != nil {
                            VStack {
                                HStack {
                                    PixelInfoOverlay(pixelInfo: viewModel.pixelInfo)
                                        .padding(8)
                                    Spacer()
                                }
                                Spacer()
                            }
                        }
                    } else {
                        Color(nsColor: .windowBackgroundColor)
                        emptyState
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)

                if viewModel.isFileLoaded {
                    Divider()
                    TransportBar()
                }
            }

            // Right: Side panel
            if showSidePanel {
                SidePanel()
                    .frame(minWidth: 220, idealWidth: 260, maxWidth: 320)
            }
        }
        .frame(minWidth: 900, minHeight: 600)
        .background(Color(nsColor: .windowBackgroundColor))
        .onDrop(of: [.fileURL], isTargeted: nil) { providers in
            handleDrop(providers)
        }
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button(action: { showSidePanel.toggle() }) {
                    Image(systemName: "sidebar.right")
                }
                .help("Toggle Side Panel")
            }
        }
    }

    @ViewBuilder
    private var canvasArea: some View {
        if let renderer = viewModel.renderer {
            GeometryReader { geo in
                MetalCanvasView(renderer: renderer, onScrollWheel: { delta in
                    viewModel.zoom(by: delta)
                })
                .gesture(magnifyGesture)
                .gesture(dragGesture)
                .onContinuousHover { phase in
                    switch phase {
                    case .active(let location):
                        viewModel.inspectPixel(viewPoint: location, viewSize: geo.size)
                    case .ended:
                        viewModel.clearPixelInfo()
                    }
                }
                .onAppear { canvasSize = geo.size }
                .onChange(of: geo.size) { _, newSize in canvasSize = newSize }
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 16) {
            Image(systemName: "photo.on.rectangle")
                .font(.system(size: 48))
                .foregroundStyle(.secondary)
            Text("Drop a YUV/RGB file here or use File > Open")
                .font(.title3)
                .foregroundStyle(.secondary)
            Text("Supported: YUV420P, NV12, RGB24, RGBA, and more")
                .font(.caption)
                .foregroundStyle(.tertiary)
        }
    }

    private var magnifyGesture: some Gesture {
        MagnifyGesture()
            .onChanged { value in
                viewModel.zoom(by: value.magnification - 1.0)
            }
    }

    private var dragGesture: some Gesture {
        DragGesture()
            .onChanged { value in
                let delta = CGSize(
                    width: value.translation.width - lastDragTranslation.width,
                    height: value.translation.height - lastDragTranslation.height
                )
                lastDragTranslation = value.translation
                viewModel.pan(by: delta)
            }
            .onEnded { _ in
                lastDragTranslation = .zero
            }
    }

    private func handleDrop(_ providers: [NSItemProvider]) -> Bool {
        guard let provider = providers.first else { return false }
        provider.loadItem(forTypeIdentifier: "public.file-url", options: nil) { item, _ in
            guard let data = item as? Data,
                  let url = URL(dataRepresentation: data, relativeTo: nil)
            else { return }
            DispatchQueue.main.async {
                viewModel.openFile(url: url)
            }
        }
        return true
    }
}
