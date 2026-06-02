import Metal
import MetalKit
import simd

final class MetalRenderer: NSObject, MTKViewDelegate, @unchecked Sendable {
    let device: MTLDevice
    private let commandQueue: MTLCommandQueue
    private let textureUploader: TextureUploader

    private var pipelineYUVPlanar: MTLRenderPipelineState?
    private var pipelineYUVPlanar10: MTLRenderPipelineState?
    private var pipelineNV12: MTLRenderPipelineState?
    private var pipelineNV21: MTLRenderPipelineState?
    private var pipelineNV16: MTLRenderPipelineState?
    private var pipelineP010: MTLRenderPipelineState?
    private var pipelineYUYV: MTLRenderPipelineState?
    private var pipelineUYVY: MTLRenderPipelineState?
    private var pipelineYVYU: MTLRenderPipelineState?
    private var pipelineGray: MTLRenderPipelineState?
    private var pipelineRGBA: MTLRenderPipelineState?

    private var currentTextures: [MTLTexture] = []
    private var currentFormat: PixelFormat = .yuv420p
    private var transformMatrix = matrix_identity_float4x4
    private var texTransformMatrix = matrix_identity_float4x4

    var zoomScale: Float = 1.0 {
        didSet { updateTransform() }
    }
    var panX: Float = 0.0 {
        didSet { updateTransform() }
    }
    var panY: Float = 0.0 {
        didSet { updateTransform() }
    }
    var rotation: Int = 0 {
        didSet { updateTexTransform() }
    }
    var flipHorizontal: Bool = false {
        didSet { updateTexTransform() }
    }
    var aspectRatio: Float = 16.0 / 9.0

    private var viewportSize: CGSize = .zero

    init?(device: MTLDevice? = MTLCreateSystemDefaultDevice()) {
        guard let device = device,
              let queue = device.makeCommandQueue()
        else { return nil }

        self.device = device
        self.commandQueue = queue
        self.textureUploader = TextureUploader(device: device)
        super.init()
        buildPipelines()
    }

    private func buildPipelines() {
        guard let library = try? device.makeDefaultLibrary(bundle: Bundle.main) else {
            print("[MetalRenderer] Failed to load Metal library from bundle")
            return
        }

        let vertexFunc = library.makeFunction(name: "vertexShader")

        func makePipeline(fragment: String) -> MTLRenderPipelineState? {
            let descriptor = MTLRenderPipelineDescriptor()
            descriptor.vertexFunction = vertexFunc
            descriptor.fragmentFunction = library.makeFunction(name: fragment)
            descriptor.colorAttachments[0].pixelFormat = .bgra8Unorm
            return try? device.makeRenderPipelineState(descriptor: descriptor)
        }

        pipelineYUVPlanar = makePipeline(fragment: "fragmentYUVPlanar")
        pipelineYUVPlanar10 = makePipeline(fragment: "fragmentYUVPlanar10")
        pipelineNV12 = makePipeline(fragment: "fragmentNV12")
        pipelineNV21 = makePipeline(fragment: "fragmentNV21")
        pipelineNV16 = makePipeline(fragment: "fragmentNV16")
        pipelineP010 = makePipeline(fragment: "fragmentP010")
        pipelineYUYV = makePipeline(fragment: "fragmentYUYV")
        pipelineUYVY = makePipeline(fragment: "fragmentUYVY")
        pipelineYVYU = makePipeline(fragment: "fragmentYVYU")
        pipelineGray = makePipeline(fragment: "fragmentGray")
        pipelineRGBA = makePipeline(fragment: "fragmentRGBA")
    }

    func clearFrame() {
        currentTextures = []
    }

    func uploadFrame(data: Data, layout: FrameLayout) {
        currentFormat = layout.format
        aspectRatio = Float(layout.width) / Float(layout.height)
        currentTextures = textureUploader.uploadTextures(frameData: data, layout: layout)
        updateTransform()
    }

    private func updateTexTransform() {
        let angle = Float(rotation) * .pi / 180.0
        let cosA = cos(angle)
        let sinA = sin(angle)

        let rotMatrix = simd_float4x4(columns: (
            SIMD4<Float>(cosA, sinA, 0, 0),
            SIMD4<Float>(-sinA, cosA, 0, 0),
            SIMD4<Float>(0, 0, 1, 0),
            SIMD4<Float>(0, 0, 0, 1)
        ))

        let flipX: Float = flipHorizontal ? -1.0 : 1.0
        let flipMatrix = simd_float4x4(diagonal: SIMD4<Float>(flipX, 1, 1, 1))

        texTransformMatrix = rotMatrix * flipMatrix
        updateTransform()
    }

    private func updateTransform() {
        guard viewportSize.width > 0, viewportSize.height > 0 else {
            transformMatrix = matrix_identity_float4x4
            return
        }

        let isRotated90 = (rotation % 180) != 0
        let effectiveAspect = isRotated90 ? (1.0 / aspectRatio) : aspectRatio

        let viewAspect = Float(viewportSize.width / viewportSize.height)
        var scaleX: Float = 1.0
        var scaleY: Float = 1.0

        if effectiveAspect > viewAspect {
            scaleY = viewAspect / effectiveAspect
        } else {
            scaleX = effectiveAspect / viewAspect
        }

        let scale = simd_float4x4(diagonal: SIMD4<Float>(scaleX * zoomScale, scaleY * zoomScale, 1, 1))
        let translation = simd_float4x4(columns: (
            SIMD4<Float>(1, 0, 0, 0),
            SIMD4<Float>(0, 1, 0, 0),
            SIMD4<Float>(0, 0, 1, 0),
            SIMD4<Float>(panX, panY, 0, 1)
        ))
        transformMatrix = translation * scale
    }

    private func pipeline(for format: PixelFormat) -> MTLRenderPipelineState? {
        switch format {
        case .yuv420p, .yuv422p, .yuv444p:
            return pipelineYUVPlanar
        case .yuv420p10le, .yuv422p10le:
            return pipelineYUVPlanar10
        case .nv12:
            return pipelineNV12
        case .nv21:
            return pipelineNV21
        case .nv16:
            return pipelineNV16
        case .p010:
            return pipelineP010
        case .yuyv:
            return pipelineYUYV
        case .uyvy:
            return pipelineUYVY
        case .yvyu:
            return pipelineYVYU
        case .gray:
            return pipelineGray
        case .rgb24, .bgr24, .rgba, .bgra, .argb, .abgr, .rgb565:
            return pipelineRGBA
        }
    }

    // MARK: - MTKViewDelegate

    func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {
        viewportSize = size
        updateTransform()
    }

    func draw(in view: MTKView) {
        guard let drawable = view.currentDrawable,
              let passDescriptor = view.currentRenderPassDescriptor,
              let commandBuffer = commandQueue.makeCommandBuffer(),
              let encoder = commandBuffer.makeRenderCommandEncoder(descriptor: passDescriptor)
        else { return }

        if !currentTextures.isEmpty, let pipeline = pipeline(for: currentFormat) {
            encoder.setRenderPipelineState(pipeline)

            var matrix = transformMatrix
            encoder.setVertexBytes(&matrix, length: MemoryLayout<simd_float4x4>.size, index: 0)

            var texMatrix = texTransformMatrix
            encoder.setVertexBytes(&texMatrix, length: MemoryLayout<simd_float4x4>.size, index: 1)

            for (index, texture) in currentTextures.enumerated() {
                encoder.setFragmentTexture(texture, index: index)
            }

            encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 6)
        }

        encoder.endEncoding()

        commandBuffer.present(drawable)
        commandBuffer.commit()
    }
}
