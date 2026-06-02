import Foundation

enum PixelFormat: String, CaseIterable, Identifiable, Sendable {
    // YUV Planar 8-bit
    case yuv420p
    case yuv422p
    case yuv444p
    // YUV Planar 10-bit
    case yuv420p10le
    case yuv422p10le
    // YUV Semi-Planar 8-bit
    case nv12
    case nv21
    case nv16
    // YUV Semi-Planar 10-bit
    case p010
    // YUV Packed
    case yuyv
    case uyvy
    case yvyu
    // Gray
    case gray
    // RGB
    case rgb24
    case bgr24
    case rgba
    case bgra
    case argb
    case abgr
    case rgb565

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .yuv420p:     return "YUV 4:2:0 Planar"
        case .yuv422p:     return "YUV 4:2:2 Planar"
        case .yuv444p:     return "YUV 4:4:4 Planar"
        case .yuv420p10le: return "YUV420P 10-bit LE"
        case .yuv422p10le: return "YUV422P 10-bit LE"
        case .nv12:        return "NV12 (Y + UV)"
        case .nv21:        return "NV21 (Y + VU)"
        case .nv16:        return "NV16 (Y + UV 4:2:2)"
        case .p010:        return "P010 (10-bit NV12)"
        case .yuyv:        return "YUYV (Packed 4:2:2)"
        case .uyvy:        return "UYVY (Packed 4:2:2)"
        case .yvyu:        return "YVYU (Packed 4:2:2)"
        case .gray:        return "Gray (Y only)"
        case .rgb24:       return "RGB24"
        case .bgr24:       return "BGR24"
        case .rgba:        return "RGBA"
        case .bgra:        return "BGRA"
        case .argb:        return "ARGB"
        case .abgr:        return "ABGR"
        case .rgb565:      return "RGB565"
        }
    }

    var bitsPerPixel: Int {
        switch self {
        case .yuv420p, .nv12, .nv21:       return 12
        case .yuv422p, .yuyv, .uyvy, .yvyu, .nv16: return 16
        case .yuv444p, .rgb24, .bgr24:     return 24
        case .rgba, .bgra, .argb, .abgr:   return 32
        case .yuv420p10le, .p010:          return 24  // 12 bits * 2 bytes per sample
        case .yuv422p10le:                 return 32  // 16 bits * 2 bytes per sample
        case .gray:                        return 8
        case .rgb565:                      return 16
        }
    }

    var planeCount: Int {
        switch self {
        case .yuv420p, .yuv422p, .yuv444p, .yuv420p10le, .yuv422p10le: return 3
        case .nv12, .nv21, .nv16, .p010: return 2
        case .yuyv, .uyvy, .yvyu, .gray, .rgb24, .bgr24, .rgba, .bgra, .argb, .abgr, .rgb565: return 1
        }
    }

    var isYUV: Bool {
        switch self {
        case .rgb24, .bgr24, .rgba, .bgra, .argb, .abgr, .rgb565: return false
        case .gray: return false
        default: return true
        }
    }

    var isPlanar: Bool {
        switch self {
        case .yuv420p, .yuv422p, .yuv444p, .yuv420p10le, .yuv422p10le: return true
        case .nv12, .nv21, .nv16, .p010: return true
        default: return false
        }
    }

    var is10Bit: Bool {
        switch self {
        case .yuv420p10le, .yuv422p10le, .p010: return true
        default: return false
        }
    }

    var chromaWidthDivisor: Int {
        switch self {
        case .yuv420p, .nv12, .nv21, .yuv422p, .yuyv, .uyvy, .yvyu, .nv16,
             .yuv420p10le, .yuv422p10le, .p010: return 2
        case .yuv444p: return 1
        case .gray, .rgb24, .bgr24, .rgba, .bgra, .argb, .abgr, .rgb565: return 1
        }
    }

    var chromaHeightDivisor: Int {
        switch self {
        case .yuv420p, .nv12, .nv21, .yuv420p10le, .p010: return 2
        default: return 1
        }
    }
}
