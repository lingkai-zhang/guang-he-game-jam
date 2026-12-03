# 折光之匣 · Turning Box

2026 光核 Game Jam 的视角解谜原型，主题为 **TURN**。

玩家透过一个透明立方体的五个窗口，看见彼此不相连的微型世界。自由拖动立方体，让不同面上的物体在透视画面中接合，改变光、道路与门的状态。

## 当前可玩内容

- 标题页与完整结局
- 任意角度的水平旋转与受限俯仰，无档位吸附
- Godot 4.7 原生 stencil buffer 六面视窗遮罩
- 透视镜头、景深缩放与自由轨道旋转
- 两个连续谜题
  1. 让分属两个面的断桥边缘与刻痕同时吻合
  2. 转动正面与右侧之间的视角，让手术机器人手臂补上夜读台灯的断臂并点亮它
- 低多边形黏土风手术室、三条随意停放的机械臂、夜读书柜与断臂台灯
- 桥梁接合、台灯点亮、门锁响应、纸鸟离匣
- 键盘与触控/鼠标输入
- 程序化音效，无外部音频依赖

## 操作

- 按住并拖动：自由旋转立方体
- 鼠标滚轮：沿视线缩放
- 点击发光的接缝或已经与机械臂接合的台灯：确认当前重合关系
- `R`：复位视角
- `H`：提示

## 运行

用 Godot 4.7 打开项目，主场景为：

```text
res://scenes/cube_inside.tscn
```

项目内已启用 Godot AI 插件，并注册 `_mcp_game_helper` autoload。Codex 客户端也已配置完成。

Windows 试玩包放在仓库外，避免 GitHub 单文件 100 MiB 限制：

```text
E:\GodotProjects\guang-he-builds\<版本>\TurningBox.exe
E:\GodotProjects\guang-he-builds\<版本>\TurningBox.pck
```

发布或上传时请把同目录的 `TurningBox.pck` 一起保留。构建目录不进入 Git；
因为 Windows exe 超过 GitHub 的单文件 100 MiB 限制，发布包应上传到 Releases。

## 代码结构

```text
scenes/cube_inside.tscn          可编辑的完整场景（约 190 个明确节点）
scripts/cube/cube_puzzle.gd      自由旋转、投影判定、stencil 初始化、谜题流程
scripts/cube/cube_hud.gd         标题、HUD、提示与结局界面
scripts/sfx.gd                   程序化音效
```

## 视觉实现

《笼中窥梦》开发访谈确认其原型使用 stencil buffer 和透视相机。本项目使用 Godot 4.7 的原生 `stencil_mode`：

- 每个面在立方体表面写入一个独立的 stencil reference；
- 该面房间的材质只在相同 reference 的像素上通过测试，所以画面被窗口轮廓裁切，而不是做成贴在立方体表面的贴图或盒子；
- 房间本身是普通 3D 场景，可以延伸得比立方体更大。透视相机看近处物体更大、远处更小，stencil 只负责裁出“窗口”，因此窗内空间可以明显比立方体自身更深；
- 摄像机绕固定立方体做轨道运动，拖动方向不会随着转到其他面而翻转；
- 房景和道具都是 `CubeRig/*World` 下的普通节点，可在编辑器中直接选择、移动、隐藏和替换；
- `Markers` 下的 Marker3D 是桥梁判定锚点；`FrontWorld/LampBridgeTip` 和
  `RightWorld/LampSocket` 是跨面台灯谜题的判定锚点，均可在 Inspector 内调整。

参考：[Game Developer - Thinking inside the box](https://www.gamedeveloper.com/design/thinking-inside-the-box-the-mind-bending-puzzles-and-realities-of-moncage)

旧版迷宫、第一版“外凸盒景”、月亮和自动朝向镜头的圆环已经从谜题中移除。
`Backdrop` 与未使用的 `BottomWorld` 仍作为场景节点保留，但在编辑器中设为隐藏，方便以后恢复或替换。
