extends Node3D

# 旋径 · Monument Maze —— Godot 版主控制器。
# 节点树见 scenes/maze.tscn。三大修复: ①遮挡淡出(board._process + 陡相机 + 矮墙)
# ②门实体升降(door.gd) ③正反翻面(try_flip + 双面网格)。

const SAVE_PATH := "user://monument_maze.save"
const SPIN_SIGN := -1.0     # 若 D-pad/罗盘视觉方向相反, 把它改成 -1.0
const SCREEN_DIRS := {"NE": Vector2i(0, -1), "SE": Vector2i(1, 0), "SW": Vector2i(0, 1), "NW": Vector2i(-1, 0)}

@onready var camera: Camera3D = $Camera3D
@onready var sun: DirectionalLight3D = $Sun
@onready var spin: Node3D = $IslandPivot/Spin
@onready var flip: Node3D = $IslandPivot/Spin/Flip
@onready var base_slab: MeshInstance3D = $IslandPivot/Spin/Flip/BaseSlab
@onready var board: Board = $IslandPivot/Spin/Flip/Board
@onready var player: Player = $IslandPivot/Spin/Player
@onready var hud: Hud = $HUD
var sfx := Sfx.new()

var idx := 0
var orient := 0
var spin_angle := 0.0
var face := 0
var front_grid: Array = []
var back_grid: Array = []
var cur_grid: Array = []
var cur_cells: Dictionary = {}
var front_cells: Dictionary = {}
var back_cells: Dictionary = {}
var W := 7
var H := 7
var pcell := Vector2i.ZERO
var moves := 0
var budget := 0
var par := 0
var flips_left := 0
var flips_max := 0
var total_shards := 0
var collected_by_face := {0: {}, 1: {}}
var screen := "title"
var busy := false
var started := false
var progress := {"unlocked": 0, "stars": {}}
var zoom := 1.0
var _cam_span := 0.0


func _ready() -> void:
	add_child(sfx)
	sun.rotation_degrees = Vector3(-55, -45, 0)
	board.camera = camera
	board.player = player
	_connect_hud()
	_load_progress()
	reset_level(clampi(progress["unlocked"], 0, MazeData.level_count() - 1))
	screen = "title"
	hud.show_title()


func _connect_hud() -> void:
	hud.start_pressed.connect(func(): _begin())
	hud.next_pressed.connect(_next_level)
	hud.replay_pressed.connect(func(): start_level(idx))
	hud.retry_pressed.connect(func(): start_level(idx))
	hud.levels_pressed.connect(open_menu)
	hud.restart_pressed.connect(func():
		if screen == "play" or screen == "loss": start_level(idx))
	hud.hint_pressed.connect(do_hint)
	hud.mute_pressed.connect(toggle_mute)
	hud.again_pressed.connect(func(): start_level(0))
	hud.level_selected.connect(func(i): start_level(i))
	hud.close_menu_pressed.connect(_close_menu)
	hud.dpad_pressed.connect(_on_dpad)
	hud.rotate_pressed.connect(func(d): try_rotate(d))
	hud.flip_pressed.connect(try_flip)


# ================= 关卡加载 =================
func reset_level(i: int) -> void:
	idx = i
	var L: Dictionary = MazeData.LEVELS[i]
	front_grid = L["front"]
	back_grid = L["back"]
	face = 0
	cur_grid = front_grid
	cur_cells = MazeData.parse_grid(cur_grid)
	W = cur_grid[0].length()
	H = cur_grid.size()
	var bm := base_slab.mesh as BoxMesh
	if bm:
		bm.size = Vector3(W * MazeData.TILE + 2.0, 1.6, H * MazeData.TILE + 2.0)
	orient = L["orient"]
	spin_angle = orient * PI / 2.0 * SPIN_SIGN
	spin.rotation.y = spin_angle
	flip.rotation.x = 0.0
	par = L["par"]
	budget = L["budget"]
	flips_max = L["flips"]
	flips_left = flips_max
	front_cells = MazeData.parse_grid(front_grid)
	back_cells = MazeData.parse_grid(back_grid) if not back_grid.is_empty() else {}
	pcell = L["start"]
	moves = 0
	total_shards = _count_shards(front_grid) + _count_shards(back_grid)
	collected_by_face = {0: {}, 1: {}}
	player.configure(Vector2i(W, H))
	player.set_cell(pcell)
	board.gates = _compute_gates()
	board.build(cur_grid, orient, {})
	_place_camera(maxi(W, H) * MazeData.TILE)
	_refresh_hud()


func start_level(i: int) -> void:
	started = true
	reset_level(i)
	screen = "play"
	hud.hide_overlays()
	_refresh_hud()


func _begin() -> void:
	start_level(clampi(progress["unlocked"], 0, MazeData.level_count() - 1))


func _next_level() -> void:
	if idx >= MazeData.level_count() - 1:
		_show_gameover()
	else:
		start_level(idx + 1)


func _count_shards(grid: Array) -> int:
	var n := 0
	for row in grid:
		n += (row as String).count("*")
	return n


func _place_camera(span: float) -> void:
	_cam_span = span
	_apply_camera()


func _apply_camera() -> void:
	var el := deg_to_rad(57.0)   # 修复①: 陡俯角
	var az := deg_to_rad(45.0)
	var fov := camera.fov if camera.fov > 0 else 40.0
	var d := (_cam_span * 0.5) / tan(deg_to_rad(fov * 0.5)) * 1.15 * zoom
	var dir := Vector3(cos(el) * sin(az), sin(el), cos(el) * cos(az))
	var target := _cam_target()
	camera.position = target + dir * d
	camera.look_at(target, Vector3.UP)
	sun.directional_shadow_max_distance = d * 2.2


# 视角中心: 开局后跟主角, 标题界面看全岛
func _cam_target() -> Vector3:
	if not started:
		return Vector3(0, 0.2, 0)
	var t := player.global_position
	t.y = 0.2
	return t


func _process(_delta: float) -> void:
	if started:
		_apply_camera()


func _zoom(factor: float) -> void:
	zoom = clampf(zoom * factor, 0.45, 1.8)
	_apply_camera()


# ================= 输入 =================
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		_on_key(event)
	elif event is InputEventMouseButton and event.pressed:
		match event.button_index:
			MOUSE_BUTTON_WHEEL_UP: _zoom(0.88)
			MOUSE_BUTTON_WHEEL_DOWN: _zoom(1.14)
			MOUSE_BUTTON_LEFT:
				if screen == "play" and not busy:
					_pick(event.position)


func _on_key(event: InputEventKey) -> void:
	match event.keycode:
		KEY_KP_9: _on_dpad("NE")
		KEY_KP_3: _on_dpad("SE")
		KEY_KP_1: _on_dpad("SW")
		KEY_KP_7: _on_dpad("NW")
		KEY_Q: try_rotate(-1)
		KEY_E, KEY_SPACE: try_rotate(1)
		KEY_F: try_flip()
		KEY_R:
			if screen == "play" or screen == "loss": start_level(idx)
		KEY_H: do_hint()
		KEY_M: toggle_mute()
		KEY_EQUAL, KEY_KP_ADD: _zoom(0.88)
		KEY_MINUS, KEY_KP_SUBTRACT: _zoom(1.14)
		KEY_ESCAPE: open_menu()
		KEY_ENTER:
			if screen == "title": _begin()
			elif screen == "complete": _next_level()
			elif screen == "loss": start_level(idx)


func _on_dpad(dir_name: String) -> void:
	if screen != "play" or busy:
		return
	var base: Vector2i = SCREEN_DIRS[dir_name]
	var d := base
	for _i in orient:                 # rotm1^orient, rotm1(x,y)=(y,-x)
		d = Vector2i(d.y, -d.x)
	_step_dir(d)


func _pick(mouse_pos: Vector2) -> void:
	var from := camera.project_ray_origin(mouse_pos)
	var dir := camera.project_ray_normal(mouse_pos)
	if absf(dir.y) < 1e-4:
		return
	var t := (0.0 - from.y) / dir.y
	if t <= 0.0:
		return
	var hit := from + dir * t
	var local: Vector3 = spin.global_transform.affine_inverse() * hit
	var gx := int(round(local.x / MazeData.TILE + (W - 1) / 2.0))
	var gy := int(round(local.z / MazeData.TILE + (H - 1) / 2.0))
	if gx < 0 or gy < 0 or gx >= W or gy >= H:
		return
	var c = cur_cells.get(Vector2i(gx, gy))
	if c == null or c["t"] == MazeData.Cell.VOID:
		return
	try_move_to(Vector2i(gx, gy))


# ================= 移动 =================
func _walkable(cell: Vector2i) -> bool:
	var c = cur_cells.get(cell)
	if c == null:
		return false
	var t: int = c["t"]
	if t == MazeData.Cell.VOID or t == MazeData.Cell.WALL:
		return false
	if t == MazeData.Cell.DOOR:
		return orient == c["req"]
	return true


func _bfs(target: Vector2i) -> Array:
	if not _walkable(target):
		return []
	if target == pcell:
		return []
	var prev := {}
	var q: Array[Vector2i] = [pcell]
	var seen := {pcell: true}
	var dirs := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	while not q.is_empty():
		var cur: Vector2i = q.pop_front()
		for dv in dirs:
			var nx: Vector2i = cur + dv
			if seen.get(nx, false) or not _walkable(nx):
				continue
			seen[nx] = true
			prev[nx] = cur
			if nx == target:
				var path: Array = []
				var c: Vector2i = target
				while c != pcell:
					path.push_front(c)
					c = prev[c]
				return path
			q.append(nx)
	return []


func try_move_to(target: Vector2i) -> void:
	if screen != "play" or busy:
		return
	if target == pcell:
		if _on_axis():
			try_rotate(1)
		elif _can_flip():
			try_flip()
		return
	var path := _bfs(target)
	if path.is_empty():
		var c = cur_cells.get(target)
		if c != null and c["t"] == MazeData.Cell.DOOR:
			var f: Dictionary = MazeData.FACING[c["req"]]
			hud.toast("这扇门朝 %s(%s)，把罗盘转到那个方向" % [f["n"], f["a"]])
		else:
			hud.toast("走不到那里——试试别的路线或转动地图")
		sfx.block()
		return
	_walk(path)


func _step_dir(d: Vector2i) -> void:
	var target := pcell + d
	if _walkable(target):
		_walk([target])
	else:
		var c = cur_cells.get(target)
		if c != null and c["t"] == MazeData.Cell.DOOR:
			var f: Dictionary = MazeData.FACING[c["req"]]
			hud.toast("门朝 %s(%s)，先转动地图" % [f["n"], f["a"]])
		sfx.block()


func _walk(path: Array) -> void:
	busy = true
	for cell in path:
		if screen != "play":
			break
		await player.step_to(cell, MazeData.STEP_TIME if path.size() <= 12 else MazeData.STEP_FAST)
		pcell = cell
		sfx.move()
		_on_enter(cell)
		if screen != "play":
			break
	busy = false
	_refresh_hud()


func _on_enter(cell: Vector2i) -> void:
	moves += 1
	var c = cur_cells.get(cell)
	if c != null and c["t"] == MazeData.Cell.SHARD and not collected_by_face[face].has(cell):
		if board.collect_shard(cell):
			collected_by_face[face][cell] = true
			sfx.shard()
			_burst(_cell_world(cell, 0.5), MazeData.COL_SHARD, 18)
			hud.toast("✦ 光屑 +1")
	_refresh_hud()
	if cell == board.exit_cell:
		win()
		return
	if moves >= budget:
		lose()
		return
	if moves == budget - 6:
		hud.toast("步数不多了，找到出口！")
	_check_stuck()


# ================= 旋转 =================
func _on_axis() -> bool:
	var c = cur_cells.get(pcell)
	return c != null and c["t"] == MazeData.Cell.AXIS


func _target_cells() -> Dictionary:
	return back_cells if face == 0 else front_cells


func _walkable_on(cells: Dictionary, cell: Vector2i, o: int) -> bool:
	var c = cells.get(cell)
	if c == null:
		return false
	var t: int = c["t"]
	if t == MazeData.Cell.VOID or t == MazeData.Cell.WALL:
		return false
	if t == MazeData.Cell.DOOR:
		return o == c["req"]
	return true


func _can_flip() -> bool:
	if back_grid.is_empty() or flips_left <= 0:
		return false
	return _walkable_on(_target_cells(), pcell, orient)


func _compute_gates() -> Dictionary:
	var g := {}
	if back_cells.is_empty():
		return g
	for pos in front_cells:
		var tf: int = front_cells[pos]["t"]
		if tf == MazeData.Cell.WALL or tf == MazeData.Cell.VOID:
			continue
		if not back_cells.has(pos):
			continue
		var tb: int = back_cells[pos]["t"]
		if tb == MazeData.Cell.WALL or tb == MazeData.Cell.VOID:
			continue
		g[pos] = true
	return g


func try_rotate(dir: int) -> void:
	if screen != "play" or busy:
		return
	if not _on_axis():
		hud.toast("走到发光的轴上，才能转动地图")
		sfx.block()
		return
	busy = true
	orient = (orient + dir + 4) % 4
	spin_angle += dir * PI / 2.0 * SPIN_SIGN
	sfx.rotate()
	_burst(_cell_world(pcell, 0.3), MazeData.COL_AXIS, 22)
	_refresh_hud()
	var tw := create_tween()
	tw.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(spin, "rotation:y", spin_angle, MazeData.ROT_TIME)
	await tw.finished
	var opened := board.refresh_doors(orient)
	if not opened.is_empty():
		for pos in opened:
			_burst(_cell_world(pos, 1.2), MazeData.COL_DOOR_OPEN, 12)
		sfx.door()
	busy = false
	_refresh_hud()
	_check_stuck()


# ================= 翻面 (修复③) =================
func try_flip() -> void:
	if screen != "play" or busy:
		return
	if not _can_flip():
		if back_grid.is_empty():
			hud.toast("本关没有背面")
		elif flips_left <= 0:
			hud.toast("翻面次数用完了")
		else:
			hud.toast("站的位置在另一面是墙/虚空，不能在这里翻面")
		sfx.block()
		return
	busy = true
	flips_left -= 1
	sfx.flip()
	_burst(_cell_world(pcell, 0.4), MazeData.COL_FACE_BACK, 20)
	var half := MazeData.FLIP_TIME * 0.5
	var tw := create_tween()
	tw.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(flip, "rotation:x", PI / 2.0, half)
	await tw.finished
	# 中点: 同坐标切换当前面, 重建棋盘 (玩家格不变)
	face = 1 - face
	cur_grid = back_grid if face == 1 else front_grid
	cur_cells = back_cells if face == 1 else front_cells
	board.gates = _compute_gates()
	board.build(cur_grid, orient, collected_by_face[face])
	player.set_cell(pcell)
	flip.rotation.x = -PI / 2.0
	var tw2 := create_tween()
	tw2.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw2.tween_property(flip, "rotation:x", 0.0, half)
	await tw2.finished
	busy = false
	_refresh_hud()
	_check_stuck()


# ================= 胜负 =================
func _collected_count() -> int:
	return collected_by_face[0].size() + collected_by_face[1].size()


func win() -> void:
	screen = "complete"
	busy = false
	sfx.win()
	_burst(_cell_world(board.exit_cell, 0.8), MazeData.COL_EXIT, 40)
	var got := _collected_count()
	var all := got == total_shards and total_shards > 0
	var eff := moves <= par
	var stars := 1 + (1 if all else 0) + (1 if eff else 0)
	var best: int = progress["stars"].get(str(idx), 0)
	if stars > best:
		progress["stars"][str(idx)] = stars
	if idx + 1 > progress["unlocked"]:
		progress["unlocked"] = mini(MazeData.level_count() - 1, idx + 1)
	_save_progress()
	hud.show_complete(idx, MazeData.LEVELS[idx]["name"], stars, got, total_shards, moves, par, idx >= MazeData.level_count() - 1)


func lose() -> void:
	screen = "loss"
	busy = false
	sfx.loss()
	hud.show_loss()


func _check_stuck() -> void:
	if screen != "play" or busy or back_grid.is_empty() or flips_left > 0:
		return
	var sol = MazeSolver.solve(front_grid, back_grid, pcell, orient, face, 0, false, false)
	if sol == null:
		hud.toast("翻面次数用尽，此路不通——按 R 重试")
		lose()


func _show_gameover() -> void:
	screen = "gameover"
	var tot := 0
	for i in MazeData.level_count():
		tot += int(progress["stars"].get(str(i), 0))
	hud.show_gameover(tot, MazeData.level_count() * 3)


# ================= 菜单 / 提示 / 静音 =================
func open_menu() -> void:
	if screen == "gameover":
		return
	hud.show_menu(MazeData.LEVELS, progress["unlocked"], progress["stars"], idx)
	screen = "menu"


func _close_menu() -> void:
	if started:
		hud.hide_overlays()
		screen = "play"
	else:
		hud.show_title()
		screen = "title"


func do_hint() -> void:
	if screen != "play":
		return
	var sol = MazeSolver.solve(front_grid, back_grid, pcell, orient, face, 0, false)
	if sol == null or (sol["actions"] as Array).is_empty():
		hud.toast("已经到出口啦！")
		return
	var a: Dictionary = sol["actions"][0]
	match a["type"]:
		"rot":
			var f: Dictionary = MazeData.FACING[a["to"]]
			hud.toast("提示：在轴上%s到 %s(%s)" % ["右转↻" if a["dir"] > 0 else "左转↺", f["n"], f["a"]])
		"flip":
			hud.toast("提示：按 F 翻面到另一侧（限次）")
		"move":
			board.mark_hint(Vector2i(a["x"], a["y"]))
			hud.toast("提示：走向高亮的地砖")


func toggle_mute() -> void:
	sfx.set_muted(not sfx.muted)


# ================= 存档 =================
func _save_progress() -> void:
	var f := ConfigFile.new()
	f.set_value("progress", "unlocked", progress["unlocked"])
	for k in progress["stars"]:
		f.set_value("stars", str(k), progress["stars"][k])
	f.save(SAVE_PATH)


func _load_progress() -> void:
	var f := ConfigFile.new()
	if f.load(SAVE_PATH) == OK:
		progress["unlocked"] = f.get_value("progress", "unlocked", 0)
		if f.has_section("stars"):
			for k in f.get_section_keys("stars"):
				progress["stars"][str(k)] = f.get_value("stars", str(k), 0)


# ================= HUD 刷新 / 特效 =================
func _refresh_hud() -> void:
	var L: Dictionary = MazeData.LEVELS[idx]
	hud.set_level_info(idx, L["name"], L["obj"])
	hud.set_compass(orient)
	hud.set_stats(_collected_count(), total_shards, moves, budget, par)
	var can_rot := screen == "play" and not busy and _on_axis()
	hud.set_rotate_enabled(can_rot)
	hud.set_flip(not back_grid.is_empty(), screen == "play" and not busy and _can_flip())
	hud.set_flips(flips_left, flips_max)


func _cell_world(cell: Vector2i, y: float) -> Vector3:
	var local := MazeData.grid_to_local(cell, Vector2i(W, H))
	local.y = y
	return board.to_global(local)


func _burst(pos: Vector3, color: Color, amount: int) -> void:
	var p := CPUParticles3D.new()
	var m := SphereMesh.new()
	m.radius = 0.07
	m.height = 0.14
	p.mesh = m
	p.amount = amount
	p.lifetime = 0.7
	p.one_shot = true
	p.explosiveness = 1.0
	p.emitting = true
	p.direction = Vector3.UP
	p.spread = 180.0
	p.initial_velocity_min = 2.0
	p.initial_velocity_max = 5.0
	p.gravity = Vector3.DOWN * 7.0
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.3
	var grad := Gradient.new()
	grad.set_color(0, color)
	grad.set_color(1, Color(color.r, color.g, color.b, 0.0))
	p.color_ramp = grad
	add_child(p)
	p.global_position = pos
	get_tree().create_timer(1.4).timeout.connect(func():
		if is_instance_valid(p): p.queue_free())
