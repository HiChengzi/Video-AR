import SwiftUI

struct NumericTextField: NSViewRepresentable {
    @Binding var value: Int
    var placeholder: String
    var onSubmit: () -> Void

    func makeNSView(context: Context) -> NSTextField {
        let field = NSTextField()
        field.placeholderString = placeholder
        field.stringValue = String(value)
        field.bezelStyle = .roundedBezel
        field.delegate = context.coordinator
        field.font = .systemFont(ofSize: NSFont.systemFontSize)
        return field
    }

    func updateNSView(_ nsView: NSTextField, context: Context) {
        let newStr = String(value)
        if nsView.stringValue != newStr && !context.coordinator.isEditing {
            nsView.stringValue = newStr
        }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    class Coordinator: NSObject, NSTextFieldDelegate, NSControlTextEditingDelegate {
        var parent: NumericTextField
        var isEditing = false

        init(_ parent: NumericTextField) {
            self.parent = parent
        }

        func controlTextDidBeginEditing(_ obj: Notification) {
            isEditing = true
        }

        func controlTextDidEndEditing(_ obj: Notification) {
            isEditing = false
            if let field = obj.object as? NSTextField {
                parent.value = Int(field.stringValue) ?? 0
            }
        }

        func controlTextDidChange(_ obj: Notification) {
            if let field = obj.object as? NSTextField {
                let filtered = field.stringValue.filter { $0.isNumber }
                if filtered != field.stringValue {
                    field.stringValue = filtered
                }
                parent.value = Int(filtered) ?? 0
            }
        }

        func control(_ control: NSControl, textView: NSTextView, doCommandBy commandSelector: Selector) -> Bool {
            if commandSelector == #selector(NSResponder.insertNewline(_:)) {
                isEditing = false
                if let field = control as? NSTextField {
                    parent.value = Int(field.stringValue) ?? 0
                }
                control.window?.makeFirstResponder(nil)
                parent.onSubmit()
                return true
            }
            return false
        }
    }
}

struct NumericDoubleTextField: NSViewRepresentable {
    @Binding var value: Double
    var placeholder: String
    var onSubmit: () -> Void

    func makeNSView(context: Context) -> NSTextField {
        let field = NSTextField()
        field.placeholderString = placeholder
        field.stringValue = value == value.rounded() ? String(Int(value)) : String(value)
        field.bezelStyle = .roundedBezel
        field.delegate = context.coordinator
        field.font = .systemFont(ofSize: NSFont.systemFontSize)
        return field
    }

    func updateNSView(_ nsView: NSTextField, context: Context) {
        let newStr = value == value.rounded() ? String(Int(value)) : String(value)
        if nsView.stringValue != newStr && !context.coordinator.isEditing {
            nsView.stringValue = newStr
        }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    class Coordinator: NSObject, NSTextFieldDelegate, NSControlTextEditingDelegate {
        var parent: NumericDoubleTextField
        var isEditing = false

        init(_ parent: NumericDoubleTextField) {
            self.parent = parent
        }

        func controlTextDidBeginEditing(_ obj: Notification) {
            isEditing = true
        }

        func controlTextDidEndEditing(_ obj: Notification) {
            isEditing = false
            if let field = obj.object as? NSTextField {
                parent.value = Double(field.stringValue) ?? 0
            }
        }

        func controlTextDidChange(_ obj: Notification) {
            if let field = obj.object as? NSTextField {
                let filtered = field.stringValue.filter { $0.isNumber || $0 == "." }
                if filtered != field.stringValue {
                    field.stringValue = filtered
                }
                parent.value = Double(filtered) ?? 0
            }
        }

        func control(_ control: NSControl, textView: NSTextView, doCommandBy commandSelector: Selector) -> Bool {
            if commandSelector == #selector(NSResponder.insertNewline(_:)) {
                isEditing = false
                if let field = control as? NSTextField {
                    parent.value = Double(field.stringValue) ?? 0
                }
                control.window?.makeFirstResponder(nil)
                parent.onSubmit()
                return true
            }
            return false
        }
    }
}

struct SidePanel: View {
    @Environment(PlayerViewModel.self) private var viewModel

    var body: some View {
        @Bindable var vm = viewModel

        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                // File info
                if viewModel.isFileLoaded {
                    fileInfoSection
                }

                Divider()

                // Format settings
                formatSection

                Divider()

                // Pixel info
                if viewModel.isFileLoaded {
                    pixelInfoSection
                }

                Spacer()

                Divider()

                HStack {
                    Spacer()
                    Text("v\(Bundle.main.appVersion)")
                        .font(.system(.caption2, design: .monospaced))
                        .foregroundStyle(.quaternary)
                    Spacer()
                }
            }
            .padding(12)
        }
        .background(Color(nsColor: .controlBackgroundColor))
    }

    private var fileInfoSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label("File", systemImage: "doc")
                .font(.headline)

            Text(viewModel.fileName)
                .font(.system(.caption, design: .monospaced))
                .lineLimit(2)
                .foregroundStyle(.secondary)

            Text("\(viewModel.totalFrames) frames")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private var formatSection: some View {
        @Bindable var vm = viewModel

        return VStack(alignment: .leading, spacing: 10) {
            Label("Format", systemImage: "rectangle.split.3x3")
                .font(.headline)

            VStack(alignment: .leading, spacing: 6) {
                Text("Resolution")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                HStack(spacing: 8) {
                    NumericTextField(value: $vm.width, placeholder: "W") {
                        viewModel.applySettings()
                    }
                    .frame(width: 70, height: 22)
                    Text("×")
                        .foregroundStyle(.secondary)
                    NumericTextField(value: $vm.height, placeholder: "H") {
                        viewModel.applySettings()
                    }
                    .frame(width: 70, height: 22)
                }
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("Pixel Format")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Picker("", selection: $vm.format) {
                    ForEach(PixelFormat.allCases) { fmt in
                        Text(fmt.displayName).tag(fmt)
                    }
                }
                .labelsHidden()
                .onChange(of: viewModel.format) { _, _ in
                    viewModel.applySettings()
                }
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("Frame Rate")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                HStack {
                    NumericDoubleTextField(value: $vm.frameRate, placeholder: "FPS") {
                        viewModel.applySettings()
                    }
                    .frame(width: 60, height: 22)
                    Text("fps")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Button("Apply") {
                viewModel.applySettings()
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.small)
        }
    }

    private var pixelInfoSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label("Pixel", systemImage: "eyedropper")
                .font(.headline)

            if let info = viewModel.pixelInfo {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        RoundedRectangle(cornerRadius: 3)
                            .fill(Color(
                                red: Double(info.r) / 255,
                                green: Double(info.g) / 255,
                                blue: Double(info.b) / 255
                            ))
                            .frame(width: 24, height: 24)
                            .border(Color.primary.opacity(0.2), width: 0.5)

                        Text("(\(info.x), \(info.y))")
                            .font(.system(.caption, design: .monospaced))
                    }

                    Text("R: \(info.r)  G: \(info.g)  B: \(info.b)")
                        .font(.system(.caption2, design: .monospaced))

                    if let y = info.yValue, let u = info.uValue, let v = info.vValue {
                        Text("Y: \(y)  U: \(u)  V: \(v)")
                            .font(.system(.caption2, design: .monospaced))
                            .foregroundStyle(.secondary)
                    }
                }
            } else {
                Text("Hover over image")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            }
        }
    }
}
