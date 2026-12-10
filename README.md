# Don't Turn Back

2026 光核 Game Jam 项目。

这是一个 2D 横版、固定镜头、房间翻页式平台游戏。当前已完成第一至第六关的可运行框架，所有可见物体仍是像素角色或纯色占位图形，后续可以逐步替换正式素材。

## 快速开始

- 引擎：Godot `4.7.x`
- 默认主场景：`res://scenes/main_menu.tscn`
- 游戏第一关入口：`res://main.tscn`
- 逻辑分辨率：`960 × 540`
- 窗口拉伸：`canvas_items`
- 缩放模式：整数倍缩放
- 像素吸附：开启 2D transform 与 vertex snapping
- 主输入：WASD

在 Godot 中打开 `project.godot`，运行主场景会进入主菜单。“开始游戏”会加载第一关；也可以直接打开 `main.tscn` 或 `levels/level_N.tscn` 调试关卡。

无界面验证：

```powershell
godot --headless --path . --editor --quit
godot --headless --path . --quit-after 3
```

## 控制与 InputMap

代码中只使用 InputMap 动作名，不直接判断物理键。

| 动作 | 默认按键 | 用途 |
| --- | --- | --- |
| `move_right` | `D`、`→` | 向右移动 |
| `move_left` | `A`、`←` | 左移；普通模式也会被 BackActionHandler 当作回头死亡 |
| `jump` | `W`、`↑`、`Space` | 跳跃、二段跳 |
| `back_action` | `A`、`←` | 明确后退死亡动作 |
| `popup_yes` | `A` | 第四关弹窗选择“是” |
| `popup_no` | `B` | 第四关弹窗选择“否” |

`S` 和 `↓` 当前未绑定，方便后续重新分配。

普通房间中：

- 玩家默认只能向房间出口方向移动。
- `A/←` 会触发标准后退死亡流程。

镜面房、双向移动房中：

- `BackActionHandler` 会被临时禁用。
- `A/←` 可以作为正常左移输入。

## 文件组织

```text
project.godot                 项目设置、主场景、InputMap
main.tscn                     第一关入口场景
README.md                     项目维护手册

scenes/main_menu.tscn         默认启动主菜单

levels/
  level_2.tscn                第二关入口
  level_3.tscn                第三关入口
  level_4.tscn                第四关入口
  level_5.tscn                第五关入口
  level_6.tscn                第六关入口

scenes/
  room.tscn                   第一关复用房间
  player.tscn                 玩家场景
  hud.tscn                    通用 HUD
  narrator_ui.tscn            叙述字幕 UI
  level_2_room.tscn           第二关复用房间
  level_3_room.tscn           第三关第一房
  level_3_mirror_room.tscn    第三关镜面房
  level_4_room.tscn           第四关房间
  trap_popup.tscn             第四关病毒弹窗
  level_5_room_1.tscn         第五关第一房
  level_5_room_2.tscn         第五关跑酷房
  level_6_room_1.tscn         第六关传送带房
  level_6_room_2.tscn         第六关双向/终点房
  level_6_room_3.tscn         第六关复杂死路房

scripts/
  menu/                       主菜单、成就持久化、设置持久化
  game/                       主流程与通用关卡切换
  player/                     玩家移动、死亡、视觉
  checkpoint/                 通用 Checkpoint
  narrator/                   叙述数据播放器与字幕 UI
  rooms/                      第一关房间管理
  ui/                         HUD
  level_2/ ... level_6/       各关独立逻辑

data/
  level_1_narration.json ... level_6_narration.json

pixels/
  player_*.png                玩家动画横向帧表
  player_sprite.gd            运行时切帧与动画状态机
  player_*.png.import         Godot 导入配置
```

`.godot/` 和 `addons/` 不是游戏内容目录。`.godot/` 已被 Git 忽略，`addons/godot_ai/` 是编辑器工具，不应随意修改。

## 主菜单

默认启动场景为 `scenes/main_menu.tscn`，包含：

- 开始游戏
- 成就
- 设置
- 开发人员
- 退出游戏

主要节点：

```text
MainMenu
├── Background
├── Center/Content
│   ├── MainPanel
│   ├── AchievementsPanel
│   ├── SettingsPanel
│   └── DevelopersPanel
└── FadeOverlay
```

按钮同时支持鼠标和键盘焦点。`ui_cancel` 会从子面板返回主菜单。

### 成就

`AchievementManager` 是 Autoload，成就和隐藏剧情进度统一保存在
`user://save_data.cfg` 的 `unlocked`、`hidden_lines` 区段。

每个关卡通关时，GameRoot 会调用：

```gdscript
AchievementManager.unlock_for_completed_scene(scene_file_path)
```

成就定义位于：

- `scripts/menu/achievement_manager.gd`

新增成就时：

1. 在 `ACHIEVEMENTS` 中加入 id、名称、说明。
2. 在 `unlock_for_completed_scene()` 的映射或对应玩法中调用 `unlock()`。

### 设置

`SettingsManager` 是 Autoload，设置统一保存在 `user://save_data.cfg`，当前支持：

- Master 音量百分比
- 全屏/窗口模式

设置会在项目启动时自动应用，并在修改时立即保存。

新增设置项时：

1. 在 `settings_manager.gd` 中增加变量、加载和应用逻辑。
2. 在 `main_menu.tscn` 的 SettingsPanel 中增加控件。

### 存档与发布

`SaveManager` 是第一个加载的 Autoload，所有玩家数据只写入一个文件：

```text
user://save_data.cfg
```

该文件位于玩家的 Godot 用户数据目录，不会进入 GitHub 仓库、源码压缩包或
游戏导出包。首次运行新版本时会自动读取旧的 `user://settings.cfg` 和
`user://achievements.cfg` 并迁移到新文件，旧文件保留作为备份。

如果需要在开发机上查看实际路径，可运行：

```gdscript
print(SaveManager.get_save_path())
```
3. 在 `main_menu.gd` 中连接信号并更新持久化值。

## 通用关卡场景结构

大多数关卡入口都复用以下结构：

```text
LevelN
├── RoomContainer             动态房间挂载点
├── RoomManager               加载、切换房间
├── CheckpointManager         死亡与复活
├── FixedCamera               固定 Camera2D
├── Player                    玩家实例
├── HUD                       通用 HUD
├── NarratorUI                叙述字幕 CanvasLayer
├── NarratorManager           叙述事件控制器
└── TransitionManager         通用关卡切换
```

主节点使用 `scripts/game/game_root.gd`。它只负责把房间、玩家、HUD、Checkpoint 和叙述系统接起来，不负责具体关卡规则。

## 通用关卡切换

`scripts/game/level_transition_manager.gd` 维护关卡顺序：

```gdscript
level_sequence = [
    "res://main.tscn",
    "res://levels/level_2.tscn",
    "res://levels/level_3.tscn",
    "res://levels/level_4.tscn",
    "res://levels/level_5.tscn",
    "res://levels/level_6.tscn",
]
```

主菜单是项目默认场景，但不属于关卡顺序。点击“开始游戏”会加载 `main.tscn`，之后由 `level_sequence` 自动推进。

当场景发出 `level_completed` 后：

1. 显示通关画面。
2. 等待 NarratorManager 播完所有 `level_complete` 台词。
3. 额外停留 `0.25` 秒。
4. 淡出黑屏 `0.55` 秒。
5. 查找当前场景的下一项并切换。

新增关卡时：

1. 新建 `levels/level_N.tscn`。
2. 使用与现有入口相同的 GameRoot 结构。
3. 在 `level_sequence` 中插入路径。
4. 保证场景中存在 `TransitionManager`、`NarratorManager`，并在 GameRoot 中填写路径。

## 玩家结构

```text
Player CharacterBody2D
├── Visual AnimatedSprite2D
├── CollisionShape2D
├── PlayerMotor
└── BackActionHandler
```

### Player

`scripts/player/player.gd` 保存：

- 玩家控制是否启用
- 死亡与无敌时间
- 二段跳开关
- 普通、镜面、双向移动模式开关
- `player_died`、`respawned`、`back_action_started` 信号

不要在 Player 里添加关卡专属谜题逻辑。

### PlayerMotor

`scripts/player/player_motor.gd` 负责：

- 左右输入
- 重力与落地
- 单次跳跃、二段跳、跳跃缓冲、土狼时间
- 短按小跳、长按高跳
- 传送带起跳时保留平台水平速度

重要参数：

```text
move_speed
ground_acceleration
air_acceleration
air_friction
gravity
jump_velocity
double_jump_velocity
jump_buffer_time
coyote_time
max_fall_speed
```

### BackActionHandler

`scripts/player/back_action_handler.gd` 是唯一的标准后退死亡流程：

1. 发出 `back_action_started`
2. 角色视觉转身
3. 播放 `player_down.png` 动画
4. 自动后退一小步
5. 发出死亡信号
6. 交给 Checkpoint 复活

需要从其他系统触发同一死亡流程时，调用：

```gdscript
player.get_node("BackActionHandler").trigger_back_sequence()
```

不要在弹窗或房间脚本里复制另一套死亡动画。

## 玩家素材替换

当前视觉节点 `Player/Visual` 使用 `scripts/player/player_sprite.gd` 在运行时生成 SpriteFrames。

默认帧表：

| 文件 | 帧数 | 单帧尺寸 | 用途 |
| --- | ---: | --- | --- |
| `pixels/player_breath.png` | 4 | `32×64` | 待机 |
| `pixels/player_walk.png` | 6 | `32×64` | 行走 |
| `pixels/player_jump.png` | 6 | `32×64` | 跳跃 |
| `pixels/player_down.png` | 8 | `32×64` | 后退死亡 |

所有帧均为横向排列。

替换要求：

- 保持 `Player/Visual` 节点名称不变。
- 保持 `AnimatedSprite2D` 类型及 `player_sprite.gd`。
- 新图建议继续使用 `32×64` 单帧、横向排列。
- 若单帧尺寸或帧数变化，修改 `player_sprite.gd` 中的 `FRAME_SIZE` 和 `CLIPS`。
- 透明背景必须保留。
- 导入过滤应使用 Nearest。
- 玩家碰撞体宽度保持接近实际可见像素宽度，避免角色肉眼已离开平台但碰撞体仍压在地面。

如果改成手动 `SpriteFrames`：

1. 删除/停用 `player_sprite.gd`。
2. 在 `Player/Visual` 的 Sprite Frames 中配置 idle、walk、jump、down。
3. 保留动画名称，或同步修改其他脚本。

## 通用房间制作方法

第一关基准房间：`scenes/room.tscn`

```text
Room
├── Background
├── BackdropPanel
├── Floor StaticBody2D
│   ├── FloorVisual ColorRect
│   ├── FloorTopLine ColorRect
│   └── CollisionShape2D
├── ExitZone Area2D
│   └── CollisionShape2D
├── Door Area2D
├── EntryPoints
│   ├── Left Marker2D
│   └── Right Marker2D
└── ExitMarker
```

标准房间设置：

1. 房间逻辑尺寸固定为 `960×540`。
2. 地面顶部通常为 `y=430`。
3. `Floor` 必须是 `StaticBody2D`。
4. 可见地面使用 `ColorRect`，碰撞使用 `CollisionShape2D`。
5. 地面 `collision_layer=1`，玩家 `collision_mask=1`。
6. 玩家 `collision_layer=2`，危险区和触发区通常设置 `collision_mask=2`。
7. 入口位置通过 Marker2D 保存，不要写死在 Player。
8. 出口使用 Area2D + `body_entered`。
9. 修改 Area2D 的 `monitoring` 时，从物理回调中必须使用 `set_deferred`。
10. 新房间第一次启用出口/危险区前，建议延迟一个 physics frame，等玩家完成换边传送。

## 固定镜头与翻页

- 每个关卡相机位置固定为 `(480, 270)`。
- 不要给 Camera2D 添加跟随脚本。
- 房间切换时只替换 `RoomContainer` 下的房间节点。
- 玩家由 RoomManager 发出的 `spawn_position` 重新放置。
- 可调用 HUD `flash_page_turn()` 增加翻页闪屏。

## Checkpoint 与复活

通用 Checkpoint 使用 `scripts/checkpoint/checkpoint_manager.gd`。

可配置：

```text
initial_checkpoint_room_index
initial_checkpoint_position
```

运行时可调用：

```gdscript
checkpoint_manager.set_checkpoint(room_index, respawn_position)
```

复活流程不会重新加载整个关卡：

1. 淡出黑屏
2. 必要时切换房间
3. 重置玩家位置和状态
4. 短暂无敌并淡入
5. 发出 `respawn_completed`

第六关使用专用 `level_6_checkpoint_controller.gd`，额外记录“当前生命是否按过右”，以决定死亡后回到 Room2 起点还是死亡位置。

## 叙述系统

文案文件位于 `data/`。每个关卡独立配置，不在 Player 或房间中硬编码。

基础结构：

```json
{
  "speaker": "叙述者",
  "opening": [],
  "room_enter": [],
  "idle": [],
  "events": {},
  "death": [],
  "level_complete": []
}
```

每条文本常用字段：

```json
{
  "id": "unique_id",
  "text": "显示文本",
  "delay_before": 0.2,
  "hold": 3.0,
  "style": "normal"
}
```

- `delay_before`：上一句结束后的停顿。
- `hold`：本句显示时间。
- `style`：`normal`、`shout`、`soft`。
- `room_enter`：通过 `room_index` 指定触发房间。
- `idle`：通过 `after_seconds` 指定静止等待时间。
- `death`：通过 `count` 或 `min_count` 指定死亡次数。
- `events`：由房间或系统通过事件 ID 触发。

NarratorManager 会：

- 排队播放文本。
- 阻止相同文本重复堆叠。
- 死亡事件使用高优先级。
- 记录静止台词进度，移动后再次静止不会回到第一句。
- 在关卡结束时等待最后一句真正播放完，再允许切场景。

## 通用 HUD

`scenes/hud.tscn` 提供：

- 房间编号 Label
- 操作提示 Label
- 淡入淡出遮罩
- 通关占位画面

HUD 通过脚本接口控制：

```gdscript
hud.set_room_label(current_room, total_rooms)
hud.fade_to_black(duration)
hud.fade_from_black(duration)
hud.flash_page_turn()
hud.show_level_complete()
```

不要直接依赖 HUD 内部 Label 路径，如果无需特殊样式。

## 各关卡地图说明

### 第一关

- 入口：`main.tscn`
- 房间场景：`scenes/room.tscn`
- 房间数：3
- 平坦地面
- 向右出口翻页
- 第三房右侧门通关
- 后退死亡

### 第二关

- 入口：`levels/level_2.tscn`
- 复用房间：`scenes/level_2_room.tscn`
- 第一房：大坑，掉入后进入第二房
- 第二房：短崖、收刺跳崖；需要贴边满速大跳
- 刺阵在地板层下方

### 第三关

- 入口：`levels/level_3.tscn`
- 第一房：`scenes/level_3_room.tscn`
- 镜面房：`scenes/level_3_mirror_room.tscn`

第一房：

- 假钥匙在玩家身后
- 真钥匙在真实坑中
- 必须用二段跳拿钥匙并返回
- 返回后真门出现

镜面房：

- 穿镜前右半地图隐藏
- 穿镜后传送到最右侧
- 镜面阶段左侧移动代表前进
- 两把钥匙开启真门

### 第四关

- 入口：`levels/level_4.tscn`
- 单房间
- 靠近门触发病毒弹窗
- A：复用标准后退死亡动画
- B：继续生成弹窗
- 弹窗不旋转，数量和位置随机堆叠
- 覆盖后从慢到快逐个关闭
- 清空后解锁门

弹窗场景：`scenes/trap_popup.tscn`

替换弹窗样式时保留：

- `TrapPopup/Window/TitleBar/TitleLabel`
- `TrapPopup/Window/BodyLabel`
- `TrapPopup/Window/TitleBar/CloseLabel`

### 第五关

- 入口：`levels/level_5.tscn`
- 第一房：机械臂抓走前方金币并丢到身后
- 第二房：交错平台跑酷
- 踩压力板后激活地面传送门
- 传送门把玩家送回第一房金币左侧
- 拾取金币后通关

### 第六关

- 入口：`levels/level_6.tscn`
- 第一房：向右传送带、岩浆、可撞碎墙
- 需要保留传送带水平速度并起跳撞墙
- 第二房：玩家下落后位于起点；左侧终点，右侧进入第三房
- 第三房：复杂平台死路，越界立即死亡
- 第三房死亡后回第二房起点
- 第二房最初未按过右时，左移死亡会逐步推进死亡点复活
- 一旦按过右，左移死亡机制回到第二房起点
- 最终在第二房向左到达终点触发结局

## 新增关卡步骤

1. 复制现有入口场景作为结构模板，不要复制运行时业务逻辑。
2. 创建 `levels/level_N.tscn`。
3. 创建该关专属房间场景，放入 `scenes/`。
4. 在 `scripts/level_N/` 中创建房间与管理器脚本。
5. 创建 `data/level_N_narration.json`。
6. 在关卡入口中配置 RoomManager、Checkpoint、NarratorManager、TransitionManager。
7. 将场景路径加入 `level_transition_manager.gd` 的 `level_sequence`。
8. 运行 `godot --headless --path . --editor --quit` 检查资源。
9. 实际运行入口场景和前一关的自动切换流程。

## 地图与素材替换建议

背景：

- 整屏背景使用 `960×540`。
- 第一/第二/第三/第四关内背景板通常为 `816×360`，位置 `(72,48)`。
- 替换时只替换视觉节点，不要删除地面碰撞、出口 Area、入口 Marker。

地面：

- 可以替换 ColorRect 为 Sprite2D，但必须保留 StaticBody2D 和 CollisionShape2D。
- 碰撞形状必须与可见地面一致。

门、钥匙、金币、机械臂：

- 可以直接替换子视觉节点。
- 不要重命名系统脚本依赖的父节点，例如 `Door`、`Coin`、`TrueKeyPickup`。
- 不要删除 Door/Area 的 CollisionShape2D。

像素导入：

- Filter：Nearest
- Mipmaps：关闭
- 不要对场景中的像素图做非整数缩放

## 编辑注意事项

- 不要提交 `project.godot` 或 `.gitignore` 中的冲突标记。
- 不要提交 `.godot/`。
- Godot `.uid` 文件建议提交。
- 修改 Area2D monitoring 时使用 `set_deferred`。
- 释放当前房间和替换碰撞体时使用 `call_deferred`，不要在物理回调中直接释放。
- 修改场景后先确认主场景和其他关卡入口仍能加载。
- 大范围规则应分别放入 Room、Manager、HUD、Narrator、Checkpoint，而不是全部写进 Player。
- 占位图改用正式素材时，保持碰撞逻辑独立。

## 测试清单

每次修改后至少检查：

- 项目能打开，无 GDScript parse error。
- 主场景能运行。
- 主菜单的开始游戏、成就、设置、开发人员面板可操作。
- 设置修改后重启项目仍然生效。
- 关卡通关成就会写入 `user://save_data.cfg`。
- WASD 输入正常。
- 普通后退死亡播放 `down` 动画。
- 复活不会重复触发危险区。
- 房间翻页不会直接跳房。
- 叙述结束台词播放完才切关卡。
- 每个关卡能从入口独立运行。
- 前一关 `level_completed` 能进入下一关。
- 像素图移动时不闪烁、不模糊。

## Git 工作流

```powershell
git pull --ff-only origin main
git switch -c feature/level-7

git add .
git commit -m "Add level 7"
git push -u origin feature/level-7
```

在 GitHub 创建 Pull Request 合并到 `main`。不要直接强制推送覆盖其他人的提交。

## 当前已知边界

- 音效已接入，但仍缺少音乐、脚步声和部分机械循环音。
- 部分关卡仍是纯色占位视觉。
- 玩家数据统一保存在 `user://save_data.cfg`，不会随项目发布。
- 第六关结局暂用通关占位画面承载叙述。
- 新增系统优先使用信号或明确方法接口，避免跨脚本直接修改大量内部字段。
