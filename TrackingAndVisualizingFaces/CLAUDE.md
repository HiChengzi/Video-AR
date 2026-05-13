# TrackingAndVisualizingFaces 技术文档

Apple 官方 ARKit 人脸追踪示例项目，基于 ARKit + SceneKit 实现。

---

## 项目结构

```
TrackingAndVisualizingFaces/
├── ARKitFaceExample/
│   ├── ViewController.swift                    # 主控制器，管理 AR 会话与人脸生命周期
│   ├── AppDelegate.swift                       # 应用启动 & ARKit 支持检查
│   ├── Utilities.swift                         # 工具扩展（矩阵转换、节点加载、材质工厂）
│   ├── Face Overlay Content/                   # 5 种人脸渲染模式
│   │   ├── VirtualContent.swift                # Protocol 定义 & 内容类型枚举
│   │   ├── TexturedFace.swift                  # 静态纹理贴图
│   │   ├── VideoTexturedFace.swift             # 摄像头视频实时纹理
│   │   ├── BlendShapeCharacter.swift           # 表情驱动 3D 角色动画
│   │   ├── FaceOcclusionOverlay.swift          # 深度遮挡效果
│   │   └── TransformVisualization.swift        # 坐标轴 + 眼球追踪可视化
│   └── Resources/
│       ├── VideoTexturedFace.shader            # Metal shader（视频纹理坐标变换）
│       ├── Assets.xcassets/                    # 图片资源（wireframeTexture 等）
│       └── Models.scnassets/                   # 3D 模型
│           ├── robotHead.scn                   # 机器人头（BlendShape 动画用）
│           ├── overlayModel.scn                # 眼镜状叠加物（遮挡模式用）
│           └── coordinateOrigin.scn            # 坐标轴模型
├── ARFaceGeometry.obj                          # 人脸网格参考文件（1220顶点）
└── Configuration/
    └── SampleCode.xcconfig                     # 构建配置
```

---

## ARFaceAnchor 数据结构

ARKit 人脸检测返回的是 `ARFaceAnchor`，包含三部分数据：

```
ARFaceAnchor
├── geometry        → 密集 3D 网格
├── blendShapes     → 52 个表情系数
└── transform       → 6DoF 头部位姿
    ├── leftEyeTransform   (iOS 12+)
    └── rightEyeTransform  (iOS 12+)
```

### 1. geometry（ARFaceGeometry）

| 属性 | 类型 | 数量 | 说明 |
|------|------|------|------|
| vertices | [simd_float3] | 1220 | 顶点 3D 坐标，**每帧更新** |
| textureCoordinates | [simd_float2] | 1220 | UV 纹理坐标，**固定不变** |
| triangleIndices | [Int16] | 3456 (1152×3) | 面片索引，**固定不变** |

数据示例：

```
顶点 (x, y, z)：
vertices[0]  = (0,      -27.4361,  61.2729)   // 鼻梁
vertices[40] = (-72.09,  37.7549, -18.694)    // 脸颊边缘
vertices[67] = (-10.96, -13.7093,  59.9439)   // 嘴唇

纹理坐标 (u, v)，值域 [0,1]：
textureCoordinates[0] = (0.500, 0.447)   // 纹理图中间偏上
textureCoordinates[1] = (0.500, 0.433)

面片索引（每 3 个构成一个三角形）：
triangleIndices = [84, 91, 2,  91, 2, 1,  65, 66, 148, ...]
```

关键特性：
- **拓扑固定**：顶点数量、连接关系、UV 永远不变，每帧只更新顶点位置
- 这意味着可以预先做好纹理映射，运行时只需更新 vertex buffer

**geometry 能做什么**：

| 应用场景 | 说明 |
|----------|------|
| 面具/贴纸 | 把 2D 图片通过 UV 贴到人脸网格上，跟随表情变形 |
| 美颜/美妆 | 在网格上叠加妆容纹理（口红、腮红、眼影） |
| 换脸 | 把另一张脸的纹理映射到当前网格 |
| 3D 面部重建 | 导出网格用于建模、3D 打印 |
| 深度遮挡 | 用网格写深度缓冲，让虚拟物体被人脸正确遮挡 |
| 视频特效 | 摄像头画面实时贴回网格，做放大/扭曲等效果 |
| 面部测量 | 利用顶点间距估算瞳距、脸宽等生物特征 |

### 2. blendShapes（表情系数）

52 个面部动作单元，每个值域 `0.0 ~ 1.0`：

```swift
faceAnchor.blendShapes[.eyeBlinkLeft]     // Float: 左眼闭合度
faceAnchor.blendShapes[.eyeBlinkRight]    // Float: 右眼闭合度
faceAnchor.blendShapes[.jawOpen]          // Float: 张嘴程度
faceAnchor.blendShapes[.mouthSmileLeft]   // Float: 左嘴角上扬
faceAnchor.blendShapes[.browDownLeft]     // Float: 左眉下压
faceAnchor.blendShapes[.cheekPuff]        // Float: 鼓腮
// ... 共 52 个
```

**blendShapes 能做什么**：

| 应用场景 | 说明 |
|----------|------|
| Animoji / Memoji | 用表情系数实时驱动虚拟角色面部动画 |
| 表情识别 | 判断用户是微笑、惊讶、眨眼等（组合多个系数） |
| 动作捕捉 | 录制表情数据，用于动画制作、影视后期 |
| 交互控制 | 用眨眼/张嘴/挑眉等触发 UI 操作（无障碍辅助） |
| 疲劳检测 | 监测眨眼频率、打哈欠（jawOpen + eyeBlink 组合） |
| 直播特效 | 实时表情驱动虚拟主播（VTuber） |
| 游戏输入 | 用面部动作控制游戏角色 |

### 3. transform（位姿）

```swift
faceAnchor.transform          // simd_float4x4: 头部在世界坐标系中的位姿
faceAnchor.leftEyeTransform   // simd_float4x4: 左眼球朝向 (iOS 12+)
faceAnchor.rightEyeTransform  // simd_float4x4: 右眼球朝向 (iOS 12+)
```

4×4 矩阵包含旋转（3×3）和平移（最后一列），描述头部 6 自由度。

**transform 能做什么**：

| 应用场景 | 说明 |
|----------|------|
| 虚拟物体定位 | 在头部位置放置帽子、眼镜、头饰等 3D 物体 |
| 头部姿态估计 | 判断点头/摇头/歪头（提取欧拉角 pitch/yaw/roll） |
| 注视检测 | 结合 eyeTransform 判断用户看向哪里 |
| AR 试妆/试戴 | 眼镜、耳环等虚拟试戴需要精确位姿 |
| 手势交互 | 头部指向作为光标（无障碍场景） |
| 距离估算 | 通过 transform 中的 Z 分量估算人脸到摄像头距离 |
| 多人脸空间关系 | 多人场景中判断各人脸相对位置 |

---

## 三类数据的协作关系

```
transform (在哪里、朝哪看)
    → 确定人脸在 3D 空间中的位置和朝向
    → 虚拟内容跟随头部移动旋转

geometry (长什么样)
    → 提供精确的面部曲面形状
    → 纹理贴图、遮挡、特效的基础

blendShapes (什么表情)
    → 描述当前面部肌肉状态
    → 驱动动画、识别情绪、交互触发
```

典型组合使用：
- **Animoji**：transform 定位 + blendShapes 驱动动画
- **美妆试戴**：transform 定位 + geometry 贴纹理
- **VTuber**：blendShapes 表情 + transform 头部动作
- **深度遮挡**：geometry 写深度 + transform 跟踪位置

---

## 5 种渲染模式

### A. TexturedFace — 静态纹理

```swift
let faceGeometry = ARSCNFaceGeometry(device: metalDevice)
faceGeometry.firstMaterial!.diffuse.contents = wireframeTexture
// 每帧更新网格顶点
faceGeometry.update(from: faceAnchor.geometry)
```

原理：ARKit 网格自带 UV → 直接贴静态图。

### B. VideoTexturedFace — 摄像头视频纹理

最复杂的模式，将实时摄像头画面映射到人脸网格：

1. 纹理源 = 摄像头画面 (`sceneView.scene.background.contents`)
2. 用自定义 Shader 将顶点位置变换为纹理坐标：

```metal
// VideoTexturedFace.shader 核心逻辑
顶点 → modelView 变换 → 投影变换 → 裁剪空间 [-1,1]
     → 映射到 UV [0,1] → 应用设备方向变换 displayTransform
     → 最终纹理坐标
```

关键点：`material.lightingModel = .constant`（无光照，直接显示视频颜色）。

### C. BlendShapeCharacter — 表情驱动动画

读取 blendShapes 系数，驱动 3D 模型节点变换：

```swift
eyeLeftNode.scale.z = 1 - eyeBlinkLeft       // 缩放 Z 轴模拟闭眼
jawNode.position.y = originalJawY - jawHeight * jawOpen  // 位移模拟张嘴
```

### D. FaceOcclusionOverlay — 深度遮挡

```swift
faceGeometry.firstMaterial!.colorBufferWriteMask = []  // 不写颜色
occlusionNode.renderingOrder = -1                       // 先渲染
```

只写深度缓冲 → 虚拟物体被真实人脸"遮挡"，产生深度层次感。

### E. TransformVisualization — 位姿与眼球

在人脸锚点位置显示坐标轴模型，并用 `leftEyeTransform` / `rightEyeTransform` 显示眼球朝向。

---

## 核心架构

```
ViewController (ARSCNViewDelegate)
    │
    ├── ARFaceTrackingConfiguration
    │   └── maximumNumberOfTrackedFaces（支持多人脸）
    │
    ├── renderer(_:nodeFor:)     → 检测到新人脸，创建内容
    ├── renderer(_:didUpdate:for:) → 每帧更新网格/表情/位姿
    └── renderer(_:didRemove:for:) → 人脸丢失，清理
            │
            ↓
    VirtualContentController (Protocol)
        func renderer(_:nodeFor:) -> SCNNode?
        func renderer(_:didUpdate:for:)
```

所有渲染模式实现同一 Protocol，通过 Tab 切换。

---

## 关键技术点

### 为什么纹理贴图能工作

ARKit 网格拓扑固定 → UV 坐标永远不变 → 纹理映射关系预先确定。
每帧只有顶点位置变化（跟随表情），贴图自动跟着变形。

### Shader 中的坐标变换链

```
3D 顶点 → Camera Space (modelView)
       → Clip Space (projection, ÷w)
       → Image Space ([0,1], flip Y)
       → Display Transform (设备方向校正)
       → 最终 UV
```

### 深度遮挡技术

不渲染颜色 + 先于其他物体渲染 = 只占据 Z-buffer 位置。
后续渲染的虚拟物体在人脸区域会被深度测试剔除。

### 硬件要求

- TrueDepth 摄像头（iPhone X 及以上）
- 必须真机运行，模拟器不支持
- iOS 11+ (基础)，iOS 12+ (眼球追踪)

---

## 与其他人脸检测方案对比

| 方案 | 输出形式 | 点数 | 3D | 表情 | 硬件要求 |
|------|----------|------|-----|------|----------|
| ARKit | 密集网格+表情+位姿 | 1220 顶点 | 真3D | 52个系数 | TrueDepth |
| Vision (Apple 2D) | 稀疏关键点 | 76 点 | 否 | 否 | 普通摄像头 |
| MediaPipe Face Mesh | 稀疏3D点 | 468 点 | 伪3D | 部分 | 普通摄像头 |
| dlib | 稀疏关键点 | 68 点 | 否 | 否 | 普通摄像头 |

ARKit 优势：真正的深度传感器数据，精度高，网格密集可直接渲染。
ARKit 劣势：仅限 iPhone X+ 前置摄像头，无法用于后置摄像头或旧设备。
