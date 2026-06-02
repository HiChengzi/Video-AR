#include <metal_stdlib>
using namespace metal;

struct VertexOut {
    float4 position [[position]];
    float2 texCoord;
};

// Full-screen quad vertices
constant float2 quadVertices[] = {
    float2(-1, -1), float2(1, -1), float2(-1, 1),
    float2(-1,  1), float2(1, -1), float2( 1, 1)
};

constant float2 quadTexCoords[] = {
    float2(0, 1), float2(1, 1), float2(0, 0),
    float2(0, 0), float2(1, 1), float2(1, 0)
};

vertex VertexOut vertexShader(uint vertexID [[vertex_id]],
                              constant float4x4 &transform [[buffer(0)]],
                              constant float4x4 &texTransform [[buffer(1)]]) {
    VertexOut out;
    float4 pos = float4(quadVertices[vertexID], 0, 1);
    out.position = transform * pos;

    float2 tc = quadTexCoords[vertexID];
    float4 centered = float4(tc.x - 0.5, tc.y - 0.5, 0, 1);
    float4 transformed = texTransform * centered;
    out.texCoord = float2(transformed.x + 0.5, transformed.y + 0.5);
    return out;
}

// BT.601 YUV -> RGB conversion matrix
constant float3x3 yuvToRGBMatrix = float3x3(
    float3(1.164,  1.164, 1.164),
    float3(0.0,   -0.392, 2.017),
    float3(1.596, -0.813, 0.0)
);

// Fragment shader for YUV Planar 8-bit (3 separate textures: Y, U, V)
fragment float4 fragmentYUVPlanar(VertexOut in [[stage_in]],
                                  texture2d<float> yTexture [[texture(0)]],
                                  texture2d<float> uTexture [[texture(1)]],
                                  texture2d<float> vTexture [[texture(2)]]) {
    constexpr sampler s(mag_filter::nearest, min_filter::nearest);

    float y = yTexture.sample(s, in.texCoord).r;
    float u = uTexture.sample(s, in.texCoord).r;
    float v = vTexture.sample(s, in.texCoord).r;

    float3 yuv = float3(y - 16.0/255.0, u - 128.0/255.0, v - 128.0/255.0);
    float3 rgb = yuvToRGBMatrix * yuv;
    return float4(saturate(rgb), 1.0);
}

// Fragment shader for YUV Planar 10-bit (r16Unorm textures, data in low 10 bits)
fragment float4 fragmentYUVPlanar10(VertexOut in [[stage_in]],
                                    texture2d<float> yTexture [[texture(0)]],
                                    texture2d<float> uTexture [[texture(1)]],
                                    texture2d<float> vTexture [[texture(2)]]) {
    constexpr sampler s(mag_filter::nearest, min_filter::nearest);

    // r16Unorm normalizes 0-65535 to 0.0-1.0, but 10-bit data uses 0-1023
    // so actual value = sample * 65535 / 1023 to get normalized 0-1 in 10-bit range
    float yRaw = yTexture.sample(s, in.texCoord).r * 65535.0 / 1023.0;
    float uRaw = uTexture.sample(s, in.texCoord).r * 65535.0 / 1023.0;
    float vRaw = vTexture.sample(s, in.texCoord).r * 65535.0 / 1023.0;

    float3 yuv = float3(yRaw - 16.0/255.0, uRaw - 128.0/255.0, vRaw - 128.0/255.0);
    float3 rgb = yuvToRGBMatrix * yuv;
    return float4(saturate(rgb), 1.0);
}

// Fragment shader for NV12 (Y texture + interleaved UV texture)
fragment float4 fragmentNV12(VertexOut in [[stage_in]],
                             texture2d<float> yTexture [[texture(0)]],
                             texture2d<float> uvTexture [[texture(1)]]) {
    constexpr sampler s(mag_filter::nearest, min_filter::nearest);

    float y = yTexture.sample(s, in.texCoord).r;
    float2 uv = uvTexture.sample(s, in.texCoord).rg;

    float3 yuv = float3(y - 16.0/255.0, uv.x - 128.0/255.0, uv.y - 128.0/255.0);
    float3 rgb = yuvToRGBMatrix * yuv;
    return float4(saturate(rgb), 1.0);
}

// Fragment shader for NV21 (Y texture + interleaved VU texture)
fragment float4 fragmentNV21(VertexOut in [[stage_in]],
                             texture2d<float> yTexture [[texture(0)]],
                             texture2d<float> vuTexture [[texture(1)]]) {
    constexpr sampler s(mag_filter::nearest, min_filter::nearest);

    float y = yTexture.sample(s, in.texCoord).r;
    float2 vu = vuTexture.sample(s, in.texCoord).rg;

    float3 yuv = float3(y - 16.0/255.0, vu.y - 128.0/255.0, vu.x - 128.0/255.0);
    float3 rgb = yuvToRGBMatrix * yuv;
    return float4(saturate(rgb), 1.0);
}

// Fragment shader for NV16 (Y + interleaved UV, 4:2:2 semi-planar)
// Same as NV12 shader - sampler handles different chroma resolution
fragment float4 fragmentNV16(VertexOut in [[stage_in]],
                             texture2d<float> yTexture [[texture(0)]],
                             texture2d<float> uvTexture [[texture(1)]]) {
    constexpr sampler s(mag_filter::nearest, min_filter::nearest);

    float y = yTexture.sample(s, in.texCoord).r;
    float2 uv = uvTexture.sample(s, in.texCoord).rg;

    float3 yuv = float3(y - 16.0/255.0, uv.x - 128.0/255.0, uv.y - 128.0/255.0);
    float3 rgb = yuvToRGBMatrix * yuv;
    return float4(saturate(rgb), 1.0);
}

// Fragment shader for P010 (10-bit NV12, r16Unorm Y + rg16Unorm UV)
fragment float4 fragmentP010(VertexOut in [[stage_in]],
                             texture2d<float> yTexture [[texture(0)]],
                             texture2d<float> uvTexture [[texture(1)]]) {
    constexpr sampler s(mag_filter::nearest, min_filter::nearest);

    // P010: data in upper 10 bits of 16-bit word, r16Unorm reads as 0-1 directly
    float y = yTexture.sample(s, in.texCoord).r;
    float2 uv = uvTexture.sample(s, in.texCoord).rg;

    float3 yuv = float3(y - 16.0/255.0, uv.x - 128.0/255.0, uv.y - 128.0/255.0);
    float3 rgb = yuvToRGBMatrix * yuv;
    return float4(saturate(rgb), 1.0);
}

// Fragment shader for packed YUYV
fragment float4 fragmentYUYV(VertexOut in [[stage_in]],
                             texture2d<float> packedTexture [[texture(0)]]) {
    constexpr sampler s(mag_filter::nearest, min_filter::nearest);

    uint texWidth = packedTexture.get_width();
    uint texHeight = packedTexture.get_height();
    uint imageWidth = texWidth * 2;

    uint px = uint(in.texCoord.x * float(imageWidth));
    uint py = uint(in.texCoord.y * float(texHeight));
    px = min(px, imageWidth - 1);
    py = min(py, texHeight - 1);

    uint macroX = px / 2;
    float4 macro = packedTexture.read(uint2(macroX, py));

    // YUYV layout: R=Y0, G=U, B=Y1, A=V
    float y = (px % 2 == 0) ? macro.r : macro.b;
    float u = macro.g;
    float v = macro.a;

    float3 yuv = float3(y - 16.0/255.0, u - 128.0/255.0, v - 128.0/255.0);
    float3 rgb = yuvToRGBMatrix * yuv;
    return float4(saturate(rgb), 1.0);
}

// Fragment shader for packed UYVY
fragment float4 fragmentUYVY(VertexOut in [[stage_in]],
                             texture2d<float> packedTexture [[texture(0)]]) {
    constexpr sampler s(mag_filter::nearest, min_filter::nearest);

    uint texWidth = packedTexture.get_width();
    uint texHeight = packedTexture.get_height();
    uint imageWidth = texWidth * 2;

    uint px = uint(in.texCoord.x * float(imageWidth));
    uint py = uint(in.texCoord.y * float(texHeight));
    px = min(px, imageWidth - 1);
    py = min(py, texHeight - 1);

    uint macroX = px / 2;
    float4 macro = packedTexture.read(uint2(macroX, py));

    // UYVY layout: R=U, G=Y0, B=V, A=Y1
    float y = (px % 2 == 0) ? macro.g : macro.a;
    float u = macro.r;
    float v = macro.b;

    float3 yuv = float3(y - 16.0/255.0, u - 128.0/255.0, v - 128.0/255.0);
    float3 rgb = yuvToRGBMatrix * yuv;
    return float4(saturate(rgb), 1.0);
}

// Fragment shader for packed YVYU
fragment float4 fragmentYVYU(VertexOut in [[stage_in]],
                             texture2d<float> packedTexture [[texture(0)]]) {
    constexpr sampler s(mag_filter::nearest, min_filter::nearest);

    uint texWidth = packedTexture.get_width();
    uint texHeight = packedTexture.get_height();
    uint imageWidth = texWidth * 2;

    uint px = uint(in.texCoord.x * float(imageWidth));
    uint py = uint(in.texCoord.y * float(texHeight));
    px = min(px, imageWidth - 1);
    py = min(py, texHeight - 1);

    uint macroX = px / 2;
    float4 macro = packedTexture.read(uint2(macroX, py));

    // YVYU layout: R=Y0, G=V, B=Y1, A=U
    float y = (px % 2 == 0) ? macro.r : macro.b;
    float v = macro.g;
    float u = macro.a;

    float3 yuv = float3(y - 16.0/255.0, u - 128.0/255.0, v - 128.0/255.0);
    float3 rgb = yuvToRGBMatrix * yuv;
    return float4(saturate(rgb), 1.0);
}

// Fragment shader for Grayscale (single channel)
fragment float4 fragmentGray(VertexOut in [[stage_in]],
                             texture2d<float> grayTexture [[texture(0)]]) {
    constexpr sampler s(mag_filter::nearest, min_filter::nearest);
    float g = grayTexture.sample(s, in.texCoord).r;
    return float4(g, g, g, 1.0);
}

// Fragment shader for RGBA / BGRA / RGB24 (pre-converted to RGBA texture)
fragment float4 fragmentRGBA(VertexOut in [[stage_in]],
                             texture2d<float> rgbaTexture [[texture(0)]]) {
    constexpr sampler s(mag_filter::nearest, min_filter::nearest);
    return rgbaTexture.sample(s, in.texCoord);
}
