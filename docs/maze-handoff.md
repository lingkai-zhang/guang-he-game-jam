# 旋径 · Monument Maze — Godot 版交接快照

> 本快照由"无 MCP 的会话"于 2026-11-24 生成。用户已确认：**在新会话中用 godot-ai MCP 实现 Godot 版**；删除范围 = **只删旧玩法 Godot 文件**。新会话请先读本文，再动手。
> 网页原型（机制与关卡数据的权威参考，已浏览器实测）：`E:\GHClones\monument-maze\index.html`（保留，不删）。

## 0. 新会话第一步：删除旧玩法文件（用户已批准此范围）

删除（旧《最后一晚·停》文字对决 + 更早残留）：
- `scenes/main.tscn`
- `scripts/main.gd`、`scripts/main.gd.uid`
- `assets/art/bg.png`、`assets/art/bg.png.import`
- `builds/windows/` 整个目录（旧测试包）
- `.trash/` 整个目录（v3 残留）

保留：`project.godot`（改 `run/main_scene` 指向新场景）、`assets/theme.tres`、`assets/fonts/main_font.ttf(+.import)`、`icon.svg(+.import)`、`addons/godot_ai`、`export_presets.cfg`、`README.md`、`.editorconfig/.gitattributes/.gitignore`、`.godot/`（缓存，自动重建）。
删除后 `project.godot` 的 `run/main_scene` 会悬空，务必在同一次改动里指向新主场景。

## 1. 玩法规格（与网页版一致的部分）

- 等距视角的漂浮迷宫岛。网格 W×H，格类型：`void` `wall` `floor` `axis`(旋转轴) `flip`(翻面轴) `door`(req=0..3) `exit` `shard`(光屑，占 floor 格)。
- 地图朝向 `orient ∈ {0,1,2,3}` = 北/东/南/西。**只有站在 axis 格上**才能 ±90° 旋转整座岛（动画 ~0.55s，easeInOut）。
- `door` 仅当 `orient == door.req` 可通行；门上要有方向徽标（箭头 + N/E/S/W），开/关状态一眼可读。
- 移动：点击格 → BFS 寻路自动走；方向键/D-pad 为**屏幕相对**方向（旋转后按键仍指向屏幕该方向）。映射：`grid = rotm1^orient(base)`，其中 `rotm1(x,y)=(y,-x)`，`base = {NE:(0,-1), SE:(1,0), SW:(0,1), NW:(-1,0)}`。
- 收集全部光屑 + 抵达 exit = 通关；星级 = 1(通关) +1(全光屑) +1(步数≤par)；步数 ≥ budget = 失败（可重试/重开）；选关 + 进度/星级本地存档。
- 设计不变量（来自用户试玩反馈，勿违反）：随机/隐藏信息必须可预判可反制；每个动作都要有即时数值/视觉反馈。

## 2. 用户点名要修的三个问题（网页版缺陷，Godot 版必须解决）

1. **视角遮挡**：等距下高墙挡住玩家/路径。方案：相机俯角更陡（约 55–60°）；墙体做矮（高度 ≈0.5–0.6 个 tile，靠颜色/描边读作墙）；再加遮挡淡出——每帧对"相机→玩家"连线，凡深度在玩家之前且屏幕包围盒与玩家重叠的墙，材质透明度降到 ~0.25（或隐藏），玩家离开后恢复。
2. **门只变色不升降**：门必须是实体 slab。关 = 升起挡路（红色发光 + 方向徽标）；开 = Tween 把 slab 下沉到地面以下（绿色 + 徽标变 ✓），门框 arch 常驻。要有明确的几何位移，不能只改颜色。
3. **正反双面（翻面）未实现**：见下节，这是本次新增核心机制。

## 3. 新增机制：正反双面（flip）

- 关卡可带第二张同尺寸网格 `back`（正面 `front` 为默认）。站在 `flip` 格上可执行"翻面"：整座岛绕水平轴做 180° 翻滚动画（~0.7s），结束后切换当前面。
- 坐标约定：`back` 网格按"翻面后所见"坐标 authored；翻面瞬间玩家格映射为 `(x, H-1-y)`，`orient` 不变。为保证能翻回来，front 的 flip 格 `(x,y)` 与 back 的 flip 格 `(x,H-1-y)` 必须成对存在。
- 门/光屑/exit 均读"当前面"的网格；求解器状态需扩为 `(x, y, orient, face, shardMask)`，翻面与旋转一样不计步数（或计 1 步，二选一并写进 par）。
- 教学节奏：前 3 关只用旋转；第 4 关引入翻面（单轴、背面只放 1 个光屑/1 扇门）；后 2 关组合旋转+翻面。

## 4. 关卡数据（front 面，6 关，已校验可解）

图例：`' '`void `#`wall `.`floor `A`axis `F`flip `E`exit `*`shard `0-3`door(req)。
网页版 Dijkstra 校验结果（minMoves / 全光屑步数）：L1 4/4，L2 10/10，L3 2/14，L4 30/30，L5 30/30，L6 30/30。

- L1 初醒 start[3,1] orient1 par6 budget16
  `["       ","   .   ","   A   ","   *   ","  #0#  ","   E   ","       "]`
- L2 双面 start[1,1] orient0 par13 budget28
  `["#######","#..A###","###.###","###1*A#","#####*#","###E.2#","#######"]`
- L3 四向 start[3,3] orient0 par18 budget34
  `["#######","###*###","###0###","#*3A1*#","###2###","###E###","#######"]`
- L4 回廊 start[1,1] orient0 par36 budget62
  `["#########","#...A..1#","#######.#","#2..A..*#","#.#######","#..A..0.#","#######.#","#E..*..A#","#########"]`
- L5 歧路 start[1,1] orient0 par36 budget62
  `["#########","#...A..1#","#######.#","#*3.A..*#","#.#######","#..A..0.#","#######.#","#E..*..A#","#########"]`
- L6 终章 start[1,1] orient0 par38 budget64
  `["#########","#.*.A..1#","#######.#","#*2.A..*#","#.#######","#..A..3.#","#######.#","#E.*.0.A#","#########"]`

翻面关卡草案（**未校验**，新会话必须用含 face 维的求解器验证后再用；不可解就移动 exit/shard/flip 直到可解）：
- L4' 翻面教学（插在 L3 后）front:
  `["#######","#..AF##","###.###","###1*A#","#####*#","###E.2#","#######"]`
  back:
  `["#######","#*....#","#.###.#","#.3*1.#","#.###.#","#.E.F##","#######"]`
  （front F(4,1) ↔ back F(4,5) 成对；背面藏额外光屑与一扇不同朝向的门。）

## 5. 校验与验证方法

- 关卡可解性：把网页版 `solve()`（Dijkstra，cost=步数，旋转/翻面免费）移植为 GDScript 或先用 python 跑 `(x,y,orient,face,mask)` 版本；**每关必须同时验证"仅通关"与"全光屑"两条路径存在**，再写进 par/budget。
- 运行时：`godot --headless` 跑主场景脚本做加载/逻辑断言；最终由用户 F5 试玩（助手无法自行运行编辑器）。
- 场景结构必须是用户可在编辑器里改的 `.tscn` 节点树；图形不要全靠代码绘制；遇到必须用户手动操作的步骤要停下告知（用户长期约束）。

## 6. 环境 / MCP 事实

- Godot 4.7.2-stable（Steam），exe `D:\Steam\steamapps\common\Godot Engine\godot.windows.opt.tools.64.exe`，self-contained（editor_data 在 exe 旁）。
- godot-ai MCP：端口 http 8001 / ws 8002；需 Godot 编辑器打开本项目且 `addons/godot_ai` 插件启用；**工具只对新开的会话可见**（会话工具列表开场固定）。
- 渲染：project.godot 现为 mobile renderer + d3d12；等距 3D 用 mobile 即可，注意透明度排序（遮挡淡出用 `ALPHA`/`transparency` 并设合理 `render_priority` 或 geometry 排序）。

## 7. 新会话交付清单

1. 执行第 0 节删除；改 `run/main_scene`。
2. 建 `scenes/maze.tscn`（可编辑节点树：Island/Board、Tiles、Doors、Player、Camera3D 等距、HUD Control、Overlays）+ `scripts/`（maze_data、board、door、player、hud、solver）。
3. 实现：旋转、翻面、门升降、遮挡淡出、点击寻路 + 屏幕相对方向、光屑/星级/步数上限/重开/选关/存档、音效与静音。
4. 用求解器校验全部关卡（含背面）可解；headless 跑通；交用户 F5。
5. 视觉对标网页原型配色（暮色紫→珊瑚→琥珀天空、奶油色石块、teal 轴、金屑、violet 出口）。
