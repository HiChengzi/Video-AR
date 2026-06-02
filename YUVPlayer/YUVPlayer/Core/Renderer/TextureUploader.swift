import Metal
import Foundation

final class TextureUploader: @unchecked Sendable {
    private let device: MTLDevice

    init(device: MTLDevice) {
        self.device = device
    }

    func createTexture(width: Int, height: Int, pixelFormat: MTLPixelFormat) -> MTLTexture? {
        guard width > 0, height > 0 else { return nil }
        let descriptor = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: pixelFormat,
            width: width,
            height: height,
            mipmapped: false
        )
        descriptor.usage = [.shaderRead]
        descriptor.storageMode = .shared
        return device.makeTexture(descriptor: descriptor)
    }

    func uploadTextures(frameData: Data, layout: FrameLayout) -> [MTLTexture] {
        switch layout.format {
        case .yuv420p, .yuv422p, .yuv444p:
            return uploadPlanarYUV(frameData: frameData, layout: layout)
        case .yuv420p10le, .yuv422p10le:
            return uploadPlanar10BitYUV(frameData: frameData, layout: layout)
        case .nv12, .nv21:
            return uploadSemiPlanarYUV(frameData: frameData, layout: layout)
        case .nv16:
            return uploadNV16(frameData: frameData, layout: layout)
        case .p010:
            return uploadP010(frameData: frameData, layout: layout)
        case .yuyv, .uyvy, .yvyu:
            return uploadPackedYUV(frameData: frameData, layout: layout)
        case .gray:
            return uploadGray(frameData: frameData, layout: layout)
        case .rgb24, .bgr24:
            return uploadRGB24(frameData: frameData, layout: layout)
        case .rgba, .bgra:
            return uploadRGBA(frameData: frameData, layout: layout)
        case .argb, .abgr:
            return uploadARGB(frameData: frameData, layout: layout)
        case .rgb565:
            return uploadRGB565(frameData: frameData, layout: layout)
        }
    }

    private func uploadPlanarYUV(frameData: Data, layout: FrameLayout) -> [MTLTexture] {
        let w = layout.width
        let h = layout.height
        let chromaW = layout.planeWidth(1)
        let chromaH = layout.planeHeight(1)

        guard let yTex = createTexture(width: w, height: h, pixelFormat: .r8Unorm),
              let uTex = createTexture(width: chromaW, height: chromaH, pixelFormat: .r8Unorm),
              let vTex = createTexture(width: chromaW, height: chromaH, pixelFormat: .r8Unorm)
        else { return [] }

        frameData.withUnsafeBytes { ptr in
            guard let base = ptr.baseAddress else { return }

            let yOffset = layout.planeOffset(0)
            let uOffset = layout.planeOffset(1)
            let vOffset = layout.planeOffset(2)

            yTex.replace(
                region: MTLRegionMake2D(0, 0, w, h),
                mipmapLevel: 0,
                withBytes: base + yOffset,
                bytesPerRow: layout.planeBytesPerRow(0)
            )
            uTex.replace(
                region: MTLRegionMake2D(0, 0, chromaW, chromaH),
                mipmapLevel: 0,
                withBytes: base + uOffset,
                bytesPerRow: layout.planeBytesPerRow(1)
            )
            vTex.replace(
                region: MTLRegionMake2D(0, 0, chromaW, chromaH),
                mipmapLevel: 0,
                withBytes: base + vOffset,
                bytesPerRow: layout.planeBytesPerRow(2)
            )
        }

        return [yTex, uTex, vTex]
    }

    private func uploadPlanar10BitYUV(frameData: Data, layout: FrameLayout) -> [MTLTexture] {
        let w = layout.width
        let h = layout.height
        let chromaW = layout.planeWidth(1)
        let chromaH = layout.planeHeight(1)

        guard let yTex = createTexture(width: w, height: h, pixelFormat: .r16Unorm),
              let uTex = createTexture(width: chromaW, height: chromaH, pixelFormat: .r16Unorm),
              let vTex = createTexture(width: chromaW, height: chromaH, pixelFormat: .r16Unorm)
        else { return [] }

        frameData.withUnsafeBytes { ptr in
            guard let base = ptr.baseAddress else { return }

            let yOffset = layout.planeOffset(0)
            let uOffset = layout.planeOffset(1)
            let vOffset = layout.planeOffset(2)

            yTex.replace(
                region: MTLRegionMake2D(0, 0, w, h),
                mipmapLevel: 0,
                withBytes: base + yOffset,
                bytesPerRow: w * 2
            )
            uTex.replace(
                region: MTLRegionMake2D(0, 0, chromaW, chromaH),
                mipmapLevel: 0,
                withBytes: base + uOffset,
                bytesPerRow: chromaW * 2
            )
            vTex.replace(
                region: MTLRegionMake2D(0, 0, chromaW, chromaH),
                mipmapLevel: 0,
                withBytes: base + vOffset,
                bytesPerRow: chromaW * 2
            )
        }

        return [yTex, uTex, vTex]
    }

    private func uploadSemiPlanarYUV(frameData: Data, layout: FrameLayout) -> [MTLTexture] {
        let w = layout.width
        let h = layout.height
        let chromaW = w / 2
        let chromaH = h / 2

        guard let yTex = createTexture(width: w, height: h, pixelFormat: .r8Unorm),
              let uvTex = createTexture(width: chromaW, height: chromaH, pixelFormat: .rg8Unorm)
        else { return [] }

        frameData.withUnsafeBytes { ptr in
            guard let base = ptr.baseAddress else { return }

            let yOffset = layout.planeOffset(0)
            let uvOffset = layout.planeOffset(1)

            yTex.replace(
                region: MTLRegionMake2D(0, 0, w, h),
                mipmapLevel: 0,
                withBytes: base + yOffset,
                bytesPerRow: w
            )
            uvTex.replace(
                region: MTLRegionMake2D(0, 0, chromaW, chromaH),
                mipmapLevel: 0,
                withBytes: base + uvOffset,
                bytesPerRow: w
            )
        }

        return [yTex, uvTex]
    }

    private func uploadNV16(frameData: Data, layout: FrameLayout) -> [MTLTexture] {
        let w = layout.width
        let h = layout.height
        let chromaW = w / 2

        guard let yTex = createTexture(width: w, height: h, pixelFormat: .r8Unorm),
              let uvTex = createTexture(width: chromaW, height: h, pixelFormat: .rg8Unorm)
        else { return [] }

        frameData.withUnsafeBytes { ptr in
            guard let base = ptr.baseAddress else { return }

            let yOffset = layout.planeOffset(0)
            let uvOffset = layout.planeOffset(1)

            yTex.replace(
                region: MTLRegionMake2D(0, 0, w, h),
                mipmapLevel: 0,
                withBytes: base + yOffset,
                bytesPerRow: w
            )
            uvTex.replace(
                region: MTLRegionMake2D(0, 0, chromaW, h),
                mipmapLevel: 0,
                withBytes: base + uvOffset,
                bytesPerRow: w
            )
        }

        return [yTex, uvTex]
    }

    private func uploadP010(frameData: Data, layout: FrameLayout) -> [MTLTexture] {
        let w = layout.width
        let h = layout.height
        let chromaW = w / 2
        let chromaH = h / 2

        guard let yTex = createTexture(width: w, height: h, pixelFormat: .r16Unorm),
              let uvTex = createTexture(width: chromaW, height: chromaH, pixelFormat: .rg16Unorm)
        else { return [] }

        frameData.withUnsafeBytes { ptr in
            guard let base = ptr.baseAddress else { return }

            let yOffset = layout.planeOffset(0)
            let uvOffset = layout.planeOffset(1)

            yTex.replace(
                region: MTLRegionMake2D(0, 0, w, h),
                mipmapLevel: 0,
                withBytes: base + yOffset,
                bytesPerRow: w * 2
            )
            uvTex.replace(
                region: MTLRegionMake2D(0, 0, chromaW, chromaH),
                mipmapLevel: 0,
                withBytes: base + uvOffset,
                bytesPerRow: w * 2
            )
        }

        return [yTex, uvTex]
    }

    private func uploadPackedYUV(frameData: Data, layout: FrameLayout) -> [MTLTexture] {
        let w = layout.width
        let h = layout.height

        guard let tex = createTexture(width: w / 2, height: h, pixelFormat: .rgba8Unorm)
        else { return [] }

        frameData.withUnsafeBytes { ptr in
            guard let base = ptr.baseAddress else { return }
            tex.replace(
                region: MTLRegionMake2D(0, 0, w / 2, h),
                mipmapLevel: 0,
                withBytes: base,
                bytesPerRow: w * 2
            )
        }

        return [tex]
    }

    private func uploadGray(frameData: Data, layout: FrameLayout) -> [MTLTexture] {
        let w = layout.width
        let h = layout.height

        guard let tex = createTexture(width: w, height: h, pixelFormat: .r8Unorm)
        else { return [] }

        frameData.withUnsafeBytes { ptr in
            guard let base = ptr.baseAddress else { return }
            tex.replace(
                region: MTLRegionMake2D(0, 0, w, h),
                mipmapLevel: 0,
                withBytes: base,
                bytesPerRow: w
            )
        }

        return [tex]
    }

    private func uploadRGB24(frameData: Data, layout: FrameLayout) -> [MTLTexture] {
        let w = layout.width
        let h = layout.height

        guard let tex = createTexture(width: w, height: h, pixelFormat: .rgba8Unorm)
        else { return [] }

        let isBGR = layout.format == .bgr24
        var rgbaData = Data(count: w * h * 4)

        frameData.withUnsafeBytes { src in
            rgbaData.withUnsafeMutableBytes { dst in
                guard let srcBase = src.baseAddress?.assumingMemoryBound(to: UInt8.self),
                      let dstBase = dst.baseAddress?.assumingMemoryBound(to: UInt8.self)
                else { return }

                for i in 0..<(w * h) {
                    let si = i * 3
                    let di = i * 4
                    if isBGR {
                        dstBase[di + 0] = srcBase[si + 2]
                        dstBase[di + 1] = srcBase[si + 1]
                        dstBase[di + 2] = srcBase[si + 0]
                    } else {
                        dstBase[di + 0] = srcBase[si + 0]
                        dstBase[di + 1] = srcBase[si + 1]
                        dstBase[di + 2] = srcBase[si + 2]
                    }
                    dstBase[di + 3] = 255
                }
            }
        }

        rgbaData.withUnsafeBytes { ptr in
            guard let base = ptr.baseAddress else { return }
            tex.replace(
                region: MTLRegionMake2D(0, 0, w, h),
                mipmapLevel: 0,
                withBytes: base,
                bytesPerRow: w * 4
            )
        }

        return [tex]
    }

    private func uploadRGBA(frameData: Data, layout: FrameLayout) -> [MTLTexture] {
        let w = layout.width
        let h = layout.height
        let isBGRA = layout.format == .bgra

        let pixelFormat: MTLPixelFormat = isBGRA ? .bgra8Unorm : .rgba8Unorm

        guard let tex = createTexture(width: w, height: h, pixelFormat: pixelFormat)
        else { return [] }

        frameData.withUnsafeBytes { ptr in
            guard let base = ptr.baseAddress else { return }
            tex.replace(
                region: MTLRegionMake2D(0, 0, w, h),
                mipmapLevel: 0,
                withBytes: base,
                bytesPerRow: w * 4
            )
        }

        return [tex]
    }

    private func uploadARGB(frameData: Data, layout: FrameLayout) -> [MTLTexture] {
        let w = layout.width
        let h = layout.height

        guard let tex = createTexture(width: w, height: h, pixelFormat: .rgba8Unorm)
        else { return [] }

        let isABGR = layout.format == .abgr
        var rgbaData = Data(count: w * h * 4)

        frameData.withUnsafeBytes { src in
            rgbaData.withUnsafeMutableBytes { dst in
                guard let srcBase = src.baseAddress?.assumingMemoryBound(to: UInt8.self),
                      let dstBase = dst.baseAddress?.assumingMemoryBound(to: UInt8.self)
                else { return }

                for i in 0..<(w * h) {
                    let si = i * 4
                    let di = i * 4
                    if isABGR {
                        // ABGR -> RGBA
                        dstBase[di + 0] = srcBase[si + 3]
                        dstBase[di + 1] = srcBase[si + 2]
                        dstBase[di + 2] = srcBase[si + 1]
                        dstBase[di + 3] = srcBase[si + 0]
                    } else {
                        // ARGB -> RGBA
                        dstBase[di + 0] = srcBase[si + 1]
                        dstBase[di + 1] = srcBase[si + 2]
                        dstBase[di + 2] = srcBase[si + 3]
                        dstBase[di + 3] = srcBase[si + 0]
                    }
                }
            }
        }

        rgbaData.withUnsafeBytes { ptr in
            guard let base = ptr.baseAddress else { return }
            tex.replace(
                region: MTLRegionMake2D(0, 0, w, h),
                mipmapLevel: 0,
                withBytes: base,
                bytesPerRow: w * 4
            )
        }

        return [tex]
    }

    private func uploadRGB565(frameData: Data, layout: FrameLayout) -> [MTLTexture] {
        let w = layout.width
        let h = layout.height

        guard let tex = createTexture(width: w, height: h, pixelFormat: .rgba8Unorm)
        else { return [] }

        var rgbaData = Data(count: w * h * 4)

        frameData.withUnsafeBytes { src in
            rgbaData.withUnsafeMutableBytes { dst in
                guard let srcBase = src.baseAddress?.assumingMemoryBound(to: UInt16.self),
                      let dstBase = dst.baseAddress?.assumingMemoryBound(to: UInt8.self)
                else { return }

                for i in 0..<(w * h) {
                    let pixel = srcBase[i]
                    let r5 = (pixel >> 11) & 0x1F
                    let g6 = (pixel >> 5) & 0x3F
                    let b5 = pixel & 0x1F

                    let di = i * 4
                    dstBase[di + 0] = UInt8((r5 * 255 + 15) / 31)
                    dstBase[di + 1] = UInt8((g6 * 255 + 31) / 63)
                    dstBase[di + 2] = UInt8((b5 * 255 + 15) / 31)
                    dstBase[di + 3] = 255
                }
            }
        }

        rgbaData.withUnsafeBytes { ptr in
            guard let base = ptr.baseAddress else { return }
            tex.replace(
                region: MTLRegionMake2D(0, 0, w, h),
                mipmapLevel: 0,
                withBytes: base,
                bytesPerRow: w * 4
            )
        }

        return [tex]
    }
}
