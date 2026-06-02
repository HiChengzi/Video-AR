# YUVPlayer — 设计文档

## 概述

macOS 原生 YUV/RGB 原始视频数据查看器（类似 vooya），用于查看未封装的原始图像/视频帧数据。

**技术栈**: SwiftUI + Metal  
**平台**: macOS 14+, Apple Silicon  
**架构**: 三层分离（Core / ViewModel / UI）

---

## MVP 功能

| # | 功能 | 说明 |
|---|------|------|
| 1 | 打开文件 | 支持 .yuv / .rgb / .raw 等任意后缀原始数据文件 |
| 2 | 格式配置 | 手动设置分辨率（宽/高）、像素格式、帧率 |
| 3 | 逐帧浏览 | 帧滑块 + 上一帧/下一帧按钮 |
| 4 | 播放控制 | 按指定帧率播放/暂停 |
| 5 | 缩放平移 | 滚轮缩放、拖拽平移 |
| 6 | 像素查看 | 鼠标悬停显示坐标、RGB/YUV 值 |
| 7 | 多格式支持 | YUV420P, YUV422P, YUV444P, NV12, NV21, YUYV, UYVY, RGB24, RGBA, BGRA, BGR24 |

---

## 架构设计

### 分层结构

```
┌─────────────────────────────────────────────┐
│            UI Layer (SwiftUI)               │  ← 可频繁替换重写
│   Views / Components / Styles              │
├─────────────────────────────────────────────┤
│           ViewModel Layer                   │  ← 桥接，暴露状态
│   PlayerViewModel / FormatSettingsVM       │
├─────────────────────────────────────────────┤
│            Core Layer                       │  ← 稳定核心，独立测试
│   Renderer / Reader / Format / Player      │
└─────────────────────────────────────────────┘
```

### 设计原则

- **UI 层**：纯展示 + 事件转发，不包含业务逻辑，可随时重写
- **ViewModel 层**：`@Observable` 暴露属性供 UI 绑定，调用 Core 能力
- **Core 层**：零 UI 依赖，纯 Swift + Metal，可独立单元测试

---

## 项目结构

```
YUVPlayer/
├── YUVPlayer.xcodeproj
├── DESIGN.md                               # 本文件
├── YUVPlayer/
│   ├── App/
│   │   └── YUVPlayerApp.swift              # App 入口
│   │
│   ├── Core/                               # 核心层
│   │   ├── Renderer/
│   │   │   ├── MetalRenderer.swift         # Metal 渲染引擎
│   │   │   ├── Shaders.metal               # GPU 着色器 (YUV→RGB)
│   │   │   └── TextureUploader.swift       # 帧数据 → Metal Texture
│   │   ├── Reader/
│   │   │   ├── RawFileReader.swift         # 文件读取 (mmap)
│   │   │   └── FrameProvider.swift         # 帧数据提供协议
│   │   ├── Format/
│   │   │   ├── PixelFormat.swift           # 像素格式枚举
│   │   │   ├── FrameLayout.swift           # 帧内存布局计算
│   │   │   └── PixelInspector.swift        # 像素值读取
│   │   └── Player/
│   │       └── PlaybackController.swift    # 播放定时器
│   │
│   ├── ViewModel/                          # 桥接层
│   │   ├── PlayerViewModel.swift           # 主 ViewModel
│   │   └── FormatSettingsViewModel.swift   # 格式配置 VM
│   │
│   ├── UI/                                 # UI 层（可随时重写）
│   │   ├── MainWindow/
│   │   │   └── ContentView.swift           # 主窗口布局
│   │   ├── Canvas/
│   │   │   └── MetalCanvasView.swift       # Metal 渲染视图
│   │   ├── Controls/
│   │   │   ├── TransportBar.swift          # 播放控制条
│   │   │   ├── FrameSlider.swift           # 帧滑块
│   │   │   └── FormatPanel.swift           # 格式设置面板
│   │   ├── Inspector/
│   │   │   └── PixelInfoOverlay.swift      # 像素信息悬浮层
│   │   └── Shared/
│   │       └── Styles.swift                # 公共样式
│   │
│   └── Resources/
│       └── Assets.xcassets
│
└── YUVPlayerTests/
    ├── FormatTests.swift
    └── ReaderTests.swift
```

---

## 核心模块设计

### 1. 像素格式系统 (PixelFormat + FrameLayout)

```swift
enum PixelFormat: String, CaseIterable {
    case yuv420p, yuv422p, yuv444p      // YUV Planar
    case nv12, nv21                      // YUV Semi-Planar
    case yuyv, uyvy                      // YUV Packed
    case rgb24, bgr24, rgba, bgra        // RGB
}

struct FrameLayout {
    let width: Int
    let height: Int
    let format: PixelFormat
    
    var frameSize: Int                   // 单帧字节数
    func planeOffset(_ plane: Int) -> Int
    func planeBytesPerRow(_ plane: Int) -> Int
}
```

**职责**：
- 定义所有支持的像素格式及其属性
- 计算帧大小、平面偏移、行步长
- 支持从文件大小反推帧数

### 2. Metal 渲染管线 (MetalRenderer + Shaders)

```
Raw Bytes → TextureUploader → Metal Texture(s) → Fragment Shader → Screen
                                                       │
                                                  YUV→RGB 转换
                                                  (BT.601 矩阵)
```

**渲染策略**：

| 格式类型 | Texture 数量 | Shader |
|----------|-------------|--------|
| YUV Planar (420/422/444) | 3 (Y + U + V) | fragmentYUVPlanar |
| NV12 | 2 (Y + UV interleaved) | fragmentNV12 |
| NV21 | 2 (Y + VU interleaved) | fragmentNV21 |
| YUYV/UYVY | 1 (packed) | fragmentYUYV |
| RGB/RGBA | 1 (RGBA) | fragmentRGBA |

**坐标变换**：通过 4x4 变换矩阵支持缩放和平移，由 Vertex Shader 处理。

### 3. 文件读取 (RawFileReader)

```swift
protocol FrameProvider {
    var frameCount: Int { get }
    var layout: FrameLayout { get }
    func frame(at index: Int) -> Data?
}
```

- 使用 `Data(contentsOf:options:.mappedIfSafe)` 进行内存映射
- 按帧偏移切片返回数据，避免全量加载
- 支持 GB 级大文件

### 4. 播放控制 (PlaybackController)

- `DisplayLink` 或 `Timer` 驱动帧推进
- 支持播放/暂停/逐帧步进/跳转
- 帧率可动态调整

### 5. 像素检测 (PixelInspector)

- 鼠标坐标 → 图像坐标映射（考虑缩放/平移）
- 直接从帧原始数据读取像素值
- 同时返回 RGB 和 YUV（如果是 YUV 格式）值

---

## ViewModel 接口

```swift
@Observable
class PlayerViewModel {
    // === 状态（UI 绑定）===
    var currentFrame: Int
    var totalFrames: Int
    var isPlaying: Bool
    var zoomScale: CGFloat
    var panOffset: CGSize
    var pixelInfo: PixelInfo?
    var isFileLoaded: Bool
    
    // === 配置 ===
    var width: Int
    var height: Int
    var format: PixelFormat
    var frameRate: Double
    
    // === 操作 ===
    func openFile(url: URL)
    func showOpenPanel()
    func applySettings()
    func play()
    func pause()
    func togglePlayback()
    func nextFrame()
    func prevFrame()
    func seekTo(frame: Int)
    func inspectPixel(at: CGPoint)
}
```

---

## 数据流

```
用户操作 (UI)
    │
    ▼
ViewModel (状态管理)
    │
    ├──→ RawFileReader.frame(at:) → 帧数据
    │
    ├──→ TextureUploader.upload(data:) → Metal Texture
    │
    ├──→ MetalRenderer.render(textures:transform:) → 屏幕显示
    │
    └──→ PixelInspector.inspect(data:at:) → 像素信息
            │
            ▼
        UI 更新 (SwiftUI)
```

---

## 键盘快捷键

| 快捷键 | 功能 |
|--------|------|
| ⌘O | 打开文件 |
| Space | 播放/暂停 |
| ← / → | 上一帧/下一帧 |
| ⌘+ / ⌘- | 放大/缩小 |
| ⌘0 | 适应窗口 |
| ⌘1 | 原始大小 (1:1) |

---

## 实现步骤

1. **搭建项目骨架** — Xcode 项目、目录结构、App 入口
2. **Core: 像素格式 + 文件读取** — PixelFormat、FrameLayout、RawFileReader
3. **Core: Metal 渲染** — MetalRenderer、Shaders.metal、TextureUploader
4. **ViewModel** — PlayerViewModel 连接 Core 层
5. **UI: 基础界面** — ContentView、MetalCanvasView、FormatPanel、TransportBar
6. **交互完善** — 缩放平移、像素查看、播放控制
7. **打磨** — 拖拽打开、记住设置、错误处理

---

## 验证方式

```bash
# 生成测试文件
ffmpeg -i input.mp4 -pix_fmt yuv420p -s 1920x1080 -frames:v 100 test_420p.yuv
ffmpeg -i input.mp4 -pix_fmt nv12 -s 1920x1080 -frames:v 100 test_nv12.yuv
ffmpeg -i input.mp4 -pix_fmt rgb24 -s 1920x1080 -frames:v 100 test_rgb24.rgb

# 验证项
1. 打开 app → 选择文件 → 设置正确参数 → 图像正确显示
2. 逐帧浏览 → 帧号正确递增/递减
3. 播放 → 帧率匹配、流畅无卡顿
4. 缩放平移 → 响应灵敏
5. 像素查看 → 值与 ffprobe 对比一致
```

---

## 后续迭代（非 MVP）

- 直方图显示
- 波形图 / 矢量示波器
- 双画面对比模式
- 格式自动检测（基于文件名/大小启发式）
- 截图保存
- 拖拽区域测量
- 10-bit / 16-bit 深度支持
