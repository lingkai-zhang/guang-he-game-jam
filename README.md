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
  2. 拖动月亮，并转动立方体，使三扇窗和暗刻排成同一条光路
- 桥梁接合、门锁响应、纸鸟离匣
- 键盘与触控/鼠标输入
- 程序化音效，无外部音频依赖

## 操作

- 按住并拖动：自由旋转立方体
- 在月亮附近按住拖动：调整月亮在轨道上的位置
- 鼠标滚轮：沿视线缩放
- 点击发光接缝或门锁：确认当前重合关系
- `R`：复位视角
- `H`：提示

## 运行

用 Godot 4.7 打开项目，主场景为：

```text
res://scenes/cube_inside.tscn
```

项目内已启用 Godot AI 插件，并注册 `_mcp_game_helper` autoload。Codex 客户端也已配置完成。

Windows 试玩包位于：

```text
builds/windows/TurningBox.exe
builds/windows/TurningBox.pck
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

- 立方体的六个面先写入独立参考值；
- 每个房景的材质只在对应参考值的像素上读取并渲染；
- 房景和道具都是 `CubeRig/*World` 下的普通场景节点，可在编辑器中直接选择、移动和替换；
- `Markers` 下的 Marker3D 是谜题判定锚点，可在 Inspector 内调整。

参考：[Game Developer - Thinking inside the box](https://www.gamedeveloper.com/design/thinking-inside-the-box-the-mind-bending-puzzles-and-realities-of-moncage)

旧版迷宫和第一版“外凸盒景”已经从工程中移除。
