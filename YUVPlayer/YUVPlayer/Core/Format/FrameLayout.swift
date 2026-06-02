import Foundation

struct FrameLayout: Sendable {
    let width: Int
    let height: Int
    let format: PixelFormat

    var frameSize: Int {
        switch format {
        case .yuv420p10le:
            return width * height * 2 + (width / 2) * (height / 2) * 2 * 2
        case .yuv422p10le:
            return width * height * 2 + (width / 2) * height * 2 * 2
        case .p010:
            return width * height * 2 + width * (height / 2) * 2
        default:
            return width * height * format.bitsPerPixel / 8
        }
    }

    func totalFrames(forFileSize fileSize: Int) -> Int {
        guard frameSize > 0 else { return 0 }
        return fileSize / frameSize
    }

    func planeSize(_ plane: Int) -> Int {
        switch format {
        case .yuv420p:
            return plane == 0 ? width * height : (width / 2) * (height / 2)
        case .yuv422p:
            return plane == 0 ? width * height : (width / 2) * height
        case .yuv444p:
            return width * height
        case .yuv420p10le:
            return plane == 0 ? width * height * 2 : (width / 2) * (height / 2) * 2
        case .yuv422p10le:
            return plane == 0 ? width * height * 2 : (width / 2) * height * 2
        case .nv12, .nv21:
            return plane == 0 ? width * height : width * (height / 2)
        case .nv16:
            return plane == 0 ? width * height : width * height
        case .p010:
            return plane == 0 ? width * height * 2 : width * (height / 2) * 2
        default:
            return frameSize
        }
    }

    func planeOffset(_ plane: Int) -> Int {
        var offset = 0
        for p in 0..<plane {
            offset += planeSize(p)
        }
        return offset
    }

    func planeWidth(_ plane: Int) -> Int {
        if plane == 0 { return width }
        switch format {
        case .nv12, .nv21, .p010:
            return width / 2
        case .nv16:
            return width / 2
        default:
            return width / format.chromaWidthDivisor
        }
    }

    func planeHeight(_ plane: Int) -> Int {
        if plane == 0 { return height }
        return height / format.chromaHeightDivisor
    }

    func planeBytesPerRow(_ plane: Int) -> Int {
        switch format {
        case .yuv420p, .yuv422p, .yuv444p:
            return planeWidth(plane)
        case .yuv420p10le, .yuv422p10le:
            return planeWidth(plane) * 2
        case .nv12, .nv21:
            return plane == 0 ? width : width
        case .nv16:
            return plane == 0 ? width : width
        case .p010:
            return plane == 0 ? width * 2 : width * 2
        case .yuyv, .uyvy, .yvyu:
            return width * 2
        case .rgb24, .bgr24:
            return width * 3
        case .rgba, .bgra, .argb, .abgr:
            return width * 4
        case .gray:
            return width
        case .rgb565:
            return width * 2
        }
    }
}
