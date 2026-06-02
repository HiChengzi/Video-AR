import Foundation

struct PixelInfo: Sendable {
    let x: Int
    let y: Int
    let r: UInt8
    let g: UInt8
    let b: UInt8
    let a: UInt8
    let yValue: UInt8?
    let uValue: UInt8?
    let vValue: UInt8?
}

struct PixelInspector: Sendable {
    let layout: FrameLayout

    func inspect(frameData: Data, atX x: Int, atY y: Int) -> PixelInfo? {
        guard x >= 0, x < layout.width, y >= 0, y < layout.height else { return nil }
        guard frameData.count >= layout.frameSize else { return nil }

        let bytes = [UInt8](frameData)

        switch layout.format {
        case .yuv420p:
            return inspectYUV420P(bytes, x: x, y: y)
        case .yuv422p:
            return inspectYUV422P(bytes, x: x, y: y)
        case .yuv444p:
            return inspectYUV444P(bytes, x: x, y: y)
        case .yuv420p10le:
            return inspectYUV420P10(bytes, x: x, y: y)
        case .yuv422p10le:
            return inspectYUV422P10(bytes, x: x, y: y)
        case .nv12:
            return inspectNV12(bytes, x: x, y: y)
        case .nv21:
            return inspectNV21(bytes, x: x, y: y)
        case .nv16:
            return inspectNV16(bytes, x: x, y: y)
        case .p010:
            return inspectP010(bytes, x: x, y: y)
        case .yuyv:
            return inspectYUYV(bytes, x: x, y: y)
        case .uyvy:
            return inspectUYVY(bytes, x: x, y: y)
        case .yvyu:
            return inspectYVYU(bytes, x: x, y: y)
        case .gray:
            return inspectGray(bytes, x: x, y: y)
        case .rgb24:
            return inspectRGB24(bytes, x: x, y: y)
        case .bgr24:
            return inspectBGR24(bytes, x: x, y: y)
        case .rgba:
            return inspectRGBA(bytes, x: x, y: y)
        case .bgra:
            return inspectBGRA(bytes, x: x, y: y)
        case .argb:
            return inspectARGB(bytes, x: x, y: y)
        case .abgr:
            return inspectABGR(bytes, x: x, y: y)
        case .rgb565:
            return inspectRGB565(bytes, x: x, y: y)
        }
    }

    // MARK: - YUV -> RGB conversion (BT.601)

    private func yuvToRGB(_ y: UInt8, _ u: UInt8, _ v: UInt8) -> (UInt8, UInt8, UInt8) {
        let yf = Float(y) - 16.0
        let uf = Float(u) - 128.0
        let vf = Float(v) - 128.0

        let r = 1.164 * yf + 1.596 * vf
        let g = 1.164 * yf - 0.392 * uf - 0.813 * vf
        let b = 1.164 * yf + 2.017 * uf

        return (clamp(r), clamp(g), clamp(b))
    }

    private func yuvToRGB10(_ y: UInt16, _ u: UInt16, _ v: UInt16) -> (UInt8, UInt8, UInt8) {
        let y8 = UInt8(min(255, Int(y) * 255 / 1023))
        let u8 = UInt8(min(255, Int(u) * 255 / 1023))
        let v8 = UInt8(min(255, Int(v) * 255 / 1023))
        return yuvToRGB(y8, u8, v8)
    }

    private func clamp(_ value: Float) -> UInt8 {
        UInt8(max(0, min(255, Int(value.rounded()))))
    }

    private func readU16LE(_ bytes: [UInt8], at offset: Int) -> UInt16 {
        UInt16(bytes[offset]) | (UInt16(bytes[offset + 1]) << 8)
    }

    // MARK: - 8-bit YUV Planar

    private func inspectYUV420P(_ bytes: [UInt8], x: Int, y: Int) -> PixelInfo? {
        let w = layout.width
        let h = layout.height
        let uPlane = w * h
        let vPlane = uPlane + (w / 2) * (h / 2)

        let yIdx = y * w + x
        let uIdx = uPlane + (y / 2) * (w / 2) + (x / 2)
        let vIdx = vPlane + (y / 2) * (w / 2) + (x / 2)
        guard vIdx < bytes.count else { return nil }

        let yVal = bytes[yIdx]
        let uVal = bytes[uIdx]
        let vVal = bytes[vIdx]
        let (r, g, b) = yuvToRGB(yVal, uVal, vVal)
        return PixelInfo(x: x, y: y, r: r, g: g, b: b, a: 255, yValue: yVal, uValue: uVal, vValue: vVal)
    }

    private func inspectYUV422P(_ bytes: [UInt8], x: Int, y: Int) -> PixelInfo? {
        let w = layout.width
        let h = layout.height
        let uPlane = w * h
        let vPlane = uPlane + (w / 2) * h

        let yIdx = y * w + x
        let uIdx = uPlane + y * (w / 2) + (x / 2)
        let vIdx = vPlane + y * (w / 2) + (x / 2)
        guard vIdx < bytes.count else { return nil }

        let yVal = bytes[yIdx]
        let uVal = bytes[uIdx]
        let vVal = bytes[vIdx]
        let (r, g, b) = yuvToRGB(yVal, uVal, vVal)
        return PixelInfo(x: x, y: y, r: r, g: g, b: b, a: 255, yValue: yVal, uValue: uVal, vValue: vVal)
    }

    private func inspectYUV444P(_ bytes: [UInt8], x: Int, y: Int) -> PixelInfo? {
        let w = layout.width
        let h = layout.height
        let uPlane = w * h
        let vPlane = uPlane + w * h

        let yIdx = y * w + x
        let uIdx = uPlane + y * w + x
        let vIdx = vPlane + y * w + x
        guard vIdx < bytes.count else { return nil }

        let yVal = bytes[yIdx]
        let uVal = bytes[uIdx]
        let vVal = bytes[vIdx]
        let (r, g, b) = yuvToRGB(yVal, uVal, vVal)
        return PixelInfo(x: x, y: y, r: r, g: g, b: b, a: 255, yValue: yVal, uValue: uVal, vValue: vVal)
    }

    // MARK: - 10-bit YUV Planar

    private func inspectYUV420P10(_ bytes: [UInt8], x: Int, y: Int) -> PixelInfo? {
        let w = layout.width
        let h = layout.height
        let yPlaneSize = w * h * 2
        let chromaW = w / 2
        let chromaH = h / 2
        let uPlaneOffset = yPlaneSize
        let vPlaneOffset = uPlaneOffset + chromaW * chromaH * 2

        let yOffset = (y * w + x) * 2
        let uOffset = uPlaneOffset + ((y / 2) * chromaW + (x / 2)) * 2
        let vOffset = vPlaneOffset + ((y / 2) * chromaW + (x / 2)) * 2
        guard vOffset + 1 < bytes.count else { return nil }

        let yVal = readU16LE(bytes, at: yOffset) & 0x3FF
        let uVal = readU16LE(bytes, at: uOffset) & 0x3FF
        let vVal = readU16LE(bytes, at: vOffset) & 0x3FF

        let (r, g, b) = yuvToRGB10(yVal, uVal, vVal)
        let y8 = UInt8(min(255, Int(yVal) * 255 / 1023))
        let u8 = UInt8(min(255, Int(uVal) * 255 / 1023))
        let v8 = UInt8(min(255, Int(vVal) * 255 / 1023))
        return PixelInfo(x: x, y: y, r: r, g: g, b: b, a: 255, yValue: y8, uValue: u8, vValue: v8)
    }

    private func inspectYUV422P10(_ bytes: [UInt8], x: Int, y: Int) -> PixelInfo? {
        let w = layout.width
        let h = layout.height
        let yPlaneSize = w * h * 2
        let chromaW = w / 2
        let uPlaneOffset = yPlaneSize
        let vPlaneOffset = uPlaneOffset + chromaW * h * 2

        let yOffset = (y * w + x) * 2
        let uOffset = uPlaneOffset + (y * chromaW + (x / 2)) * 2
        let vOffset = vPlaneOffset + (y * chromaW + (x / 2)) * 2
        guard vOffset + 1 < bytes.count else { return nil }

        let yVal = readU16LE(bytes, at: yOffset) & 0x3FF
        let uVal = readU16LE(bytes, at: uOffset) & 0x3FF
        let vVal = readU16LE(bytes, at: vOffset) & 0x3FF

        let (r, g, b) = yuvToRGB10(yVal, uVal, vVal)
        let y8 = UInt8(min(255, Int(yVal) * 255 / 1023))
        let u8 = UInt8(min(255, Int(uVal) * 255 / 1023))
        let v8 = UInt8(min(255, Int(vVal) * 255 / 1023))
        return PixelInfo(x: x, y: y, r: r, g: g, b: b, a: 255, yValue: y8, uValue: u8, vValue: v8)
    }

    // MARK: - Semi-Planar

    private func inspectNV12(_ bytes: [UInt8], x: Int, y: Int) -> PixelInfo? {
        let w = layout.width
        let h = layout.height
        let uvPlane = w * h

        let yIdx = y * w + x
        let uvOffset = uvPlane + (y / 2) * w + (x / 2) * 2
        guard uvOffset + 1 < bytes.count else { return nil }

        let yVal = bytes[yIdx]
        let uVal = bytes[uvOffset]
        let vVal = bytes[uvOffset + 1]
        let (r, g, b) = yuvToRGB(yVal, uVal, vVal)
        return PixelInfo(x: x, y: y, r: r, g: g, b: b, a: 255, yValue: yVal, uValue: uVal, vValue: vVal)
    }

    private func inspectNV21(_ bytes: [UInt8], x: Int, y: Int) -> PixelInfo? {
        let w = layout.width
        let h = layout.height
        let vuPlane = w * h

        let yIdx = y * w + x
        let vuOffset = vuPlane + (y / 2) * w + (x / 2) * 2
        guard vuOffset + 1 < bytes.count else { return nil }

        let yVal = bytes[yIdx]
        let vVal = bytes[vuOffset]
        let uVal = bytes[vuOffset + 1]
        let (r, g, b) = yuvToRGB(yVal, uVal, vVal)
        return PixelInfo(x: x, y: y, r: r, g: g, b: b, a: 255, yValue: yVal, uValue: uVal, vValue: vVal)
    }

    private func inspectNV16(_ bytes: [UInt8], x: Int, y: Int) -> PixelInfo? {
        let w = layout.width
        let h = layout.height
        let uvPlane = w * h

        let yIdx = y * w + x
        let uvOffset = uvPlane + y * w + (x / 2) * 2
        guard uvOffset + 1 < bytes.count else { return nil }

        let yVal = bytes[yIdx]
        let uVal = bytes[uvOffset]
        let vVal = bytes[uvOffset + 1]
        let (r, g, b) = yuvToRGB(yVal, uVal, vVal)
        return PixelInfo(x: x, y: y, r: r, g: g, b: b, a: 255, yValue: yVal, uValue: uVal, vValue: vVal)
    }

    private func inspectP010(_ bytes: [UInt8], x: Int, y: Int) -> PixelInfo? {
        let w = layout.width
        let h = layout.height
        let yPlaneSize = w * h * 2
        let uvPlaneOffset = yPlaneSize

        let yOffset = (y * w + x) * 2
        let uvOffset = uvPlaneOffset + (y / 2) * w * 2 + (x / 2) * 4
        guard uvOffset + 3 < bytes.count else { return nil }

        let yVal = readU16LE(bytes, at: yOffset) >> 6
        let uVal = readU16LE(bytes, at: uvOffset) >> 6
        let vVal = readU16LE(bytes, at: uvOffset + 2) >> 6

        let (r, g, b) = yuvToRGB10(yVal, uVal, vVal)
        let y8 = UInt8(min(255, Int(yVal) * 255 / 1023))
        let u8 = UInt8(min(255, Int(uVal) * 255 / 1023))
        let v8 = UInt8(min(255, Int(vVal) * 255 / 1023))
        return PixelInfo(x: x, y: y, r: r, g: g, b: b, a: 255, yValue: y8, uValue: u8, vValue: v8)
    }

    // MARK: - Packed YUV

    private func inspectYUYV(_ bytes: [UInt8], x: Int, y: Int) -> PixelInfo? {
        let w = layout.width
        let rowOffset = y * w * 2
        let pairOffset = rowOffset + (x / 2) * 4
        guard pairOffset + 3 < bytes.count else { return nil }

        let y0 = bytes[pairOffset]
        let u = bytes[pairOffset + 1]
        let y1 = bytes[pairOffset + 2]
        let v = bytes[pairOffset + 3]

        let yVal = (x % 2 == 0) ? y0 : y1
        let (r, g, b) = yuvToRGB(yVal, u, v)
        return PixelInfo(x: x, y: y, r: r, g: g, b: b, a: 255, yValue: yVal, uValue: u, vValue: v)
    }

    private func inspectUYVY(_ bytes: [UInt8], x: Int, y: Int) -> PixelInfo? {
        let w = layout.width
        let rowOffset = y * w * 2
        let pairOffset = rowOffset + (x / 2) * 4
        guard pairOffset + 3 < bytes.count else { return nil }

        let u = bytes[pairOffset]
        let y0 = bytes[pairOffset + 1]
        let v = bytes[pairOffset + 2]
        let y1 = bytes[pairOffset + 3]

        let yVal = (x % 2 == 0) ? y0 : y1
        let (r, g, b) = yuvToRGB(yVal, u, v)
        return PixelInfo(x: x, y: y, r: r, g: g, b: b, a: 255, yValue: yVal, uValue: u, vValue: v)
    }

    private func inspectYVYU(_ bytes: [UInt8], x: Int, y: Int) -> PixelInfo? {
        let w = layout.width
        let rowOffset = y * w * 2
        let pairOffset = rowOffset + (x / 2) * 4
        guard pairOffset + 3 < bytes.count else { return nil }

        let y0 = bytes[pairOffset]
        let v = bytes[pairOffset + 1]
        let y1 = bytes[pairOffset + 2]
        let u = bytes[pairOffset + 3]

        let yVal = (x % 2 == 0) ? y0 : y1
        let (r, g, b) = yuvToRGB(yVal, u, v)
        return PixelInfo(x: x, y: y, r: r, g: g, b: b, a: 255, yValue: yVal, uValue: u, vValue: v)
    }

    // MARK: - Gray

    private func inspectGray(_ bytes: [UInt8], x: Int, y: Int) -> PixelInfo? {
        let idx = y * layout.width + x
        guard idx < bytes.count else { return nil }
        let g = bytes[idx]
        return PixelInfo(x: x, y: y, r: g, g: g, b: g, a: 255, yValue: g, uValue: nil, vValue: nil)
    }

    // MARK: - RGB

    private func inspectRGB24(_ bytes: [UInt8], x: Int, y: Int) -> PixelInfo? {
        let offset = (y * layout.width + x) * 3
        guard offset + 2 < bytes.count else { return nil }
        return PixelInfo(x: x, y: y, r: bytes[offset], g: bytes[offset + 1], b: bytes[offset + 2], a: 255, yValue: nil, uValue: nil, vValue: nil)
    }

    private func inspectBGR24(_ bytes: [UInt8], x: Int, y: Int) -> PixelInfo? {
        let offset = (y * layout.width + x) * 3
        guard offset + 2 < bytes.count else { return nil }
        return PixelInfo(x: x, y: y, r: bytes[offset + 2], g: bytes[offset + 1], b: bytes[offset], a: 255, yValue: nil, uValue: nil, vValue: nil)
    }

    private func inspectRGBA(_ bytes: [UInt8], x: Int, y: Int) -> PixelInfo? {
        let offset = (y * layout.width + x) * 4
        guard offset + 3 < bytes.count else { return nil }
        return PixelInfo(x: x, y: y, r: bytes[offset], g: bytes[offset + 1], b: bytes[offset + 2], a: bytes[offset + 3], yValue: nil, uValue: nil, vValue: nil)
    }

    private func inspectBGRA(_ bytes: [UInt8], x: Int, y: Int) -> PixelInfo? {
        let offset = (y * layout.width + x) * 4
        guard offset + 3 < bytes.count else { return nil }
        return PixelInfo(x: x, y: y, r: bytes[offset + 2], g: bytes[offset + 1], b: bytes[offset], a: bytes[offset + 3], yValue: nil, uValue: nil, vValue: nil)
    }

    private func inspectARGB(_ bytes: [UInt8], x: Int, y: Int) -> PixelInfo? {
        let offset = (y * layout.width + x) * 4
        guard offset + 3 < bytes.count else { return nil }
        return PixelInfo(x: x, y: y, r: bytes[offset + 1], g: bytes[offset + 2], b: bytes[offset + 3], a: bytes[offset], yValue: nil, uValue: nil, vValue: nil)
    }

    private func inspectABGR(_ bytes: [UInt8], x: Int, y: Int) -> PixelInfo? {
        let offset = (y * layout.width + x) * 4
        guard offset + 3 < bytes.count else { return nil }
        return PixelInfo(x: x, y: y, r: bytes[offset + 3], g: bytes[offset + 2], b: bytes[offset + 1], a: bytes[offset], yValue: nil, uValue: nil, vValue: nil)
    }

    private func inspectRGB565(_ bytes: [UInt8], x: Int, y: Int) -> PixelInfo? {
        let offset = (y * layout.width + x) * 2
        guard offset + 1 < bytes.count else { return nil }
        let pixel = UInt16(bytes[offset]) | (UInt16(bytes[offset + 1]) << 8)
        let r5 = (pixel >> 11) & 0x1F
        let g6 = (pixel >> 5) & 0x3F
        let b5 = pixel & 0x1F
        let r = UInt8((r5 * 255 + 15) / 31)
        let g = UInt8((g6 * 255 + 31) / 63)
        let b = UInt8((b5 * 255 + 15) / 31)
        return PixelInfo(x: x, y: y, r: r, g: g, b: b, a: 255, yValue: nil, uValue: nil, vValue: nil)
    }
}
