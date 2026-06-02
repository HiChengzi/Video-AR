import SwiftUI

struct PixelInfoOverlay: View {
    let pixelInfo: PixelInfo?

    var body: some View {
        if let info = pixelInfo {
            VStack(alignment: .leading, spacing: 4) {
                Text("(\(info.x), \(info.y))")
                    .font(.system(.caption, design: .monospaced))
                    .bold()

                HStack(spacing: 4) {
                    RoundedRectangle(cornerRadius: 2)
                        .fill(Color(red: Double(info.r) / 255, green: Double(info.g) / 255, blue: Double(info.b) / 255))
                        .frame(width: 16, height: 16)
                        .border(Color.white.opacity(0.5), width: 0.5)

                    Text("R:\(info.r) G:\(info.g) B:\(info.b)")
                        .font(.system(.caption2, design: .monospaced))
                }

                if let y = info.yValue, let u = info.uValue, let v = info.vValue {
                    Text("Y:\(y) U:\(u) V:\(v)")
                        .font(.system(.caption2, design: .monospaced))
                        .foregroundStyle(.secondary)
                }
            }
            .padding(8)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 6))
        }
    }
}
