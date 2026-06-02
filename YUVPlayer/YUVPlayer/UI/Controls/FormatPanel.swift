import SwiftUI

struct FormatPanel: View {
    @Environment(PlayerViewModel.self) private var viewModel

    var body: some View {
        @Bindable var vm = viewModel

        VStack(alignment: .leading, spacing: 8) {
            Text("Format Settings")
                .font(.headline)

            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Width")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    TextField("Width", value: $vm.width, format: .number)
                        .textFieldStyle(.roundedBorder)
                        .frame(width: 80)
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text("Height")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    TextField("Height", value: $vm.height, format: .number)
                        .textFieldStyle(.roundedBorder)
                        .frame(width: 80)
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text("Pixel Format")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Picker("", selection: $vm.format) {
                        ForEach(PixelFormat.allCases) { fmt in
                            Text(fmt.displayName).tag(fmt)
                        }
                    }
                    .frame(width: 180)
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text("Frame Rate")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    TextField("FPS", value: $vm.frameRate, format: .number)
                        .textFieldStyle(.roundedBorder)
                        .frame(width: 60)
                }

                Button("Apply") {
                    viewModel.applySettings()
                }
                .buttonStyle(.borderedProminent)
            }
        }
        .padding(12)
    }
}
