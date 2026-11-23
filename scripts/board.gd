class_name Board
extends Node3D

# 把当前面的网格搭成 3D 岛面: 地砖/矮墙/轴/翻面/出口/门/光屑 全部由模板场景实例化。
# 负责修复①的每帧遮挡淡出。main 驱动旋转(Spin)与翻面(Flip)变换, 本脚本只管内容与淡出。

const BlockScene := preload("res://scenes/block.tscn")
const DoorScene := preload("res://scenes/door.tscn")
const ShardScene := preload("res://scenes/shard.tscn")
const RingScene := preload("res://scenes/ring.tscn")

var size := Vector2i(7, 7)
var walls: Array[Block] = []
var doors := {}          # Vector2i -> Door
var shards := {}         # Vector2i -> Shard
var exit_cell := Vector2i(-1, -1)
var flip_cells: Array[Vector2i] = []
var axis_cells: Array[Vector2i] = []

var camera: Camera3D = null
var player: Player = null

func build(grid: Array, orient: int, skip_shards: Dictionary = {}) -> void:
	_clear()
	size = Vector2i(grid[0].length(), grid.size())
	walls.clear(); doors.clear(); shards.clear(); flip_cells.clear(); axis_cells.clear()
	exit_cell = Vector2i(-1, -1)
	var cells := MazeData.parse_grid(grid)
	for pos in cells:
		var c: Dictionary = cells[pos]
		var t: int = c["t"]
		var local := MazeData.grid_to_local(pos, size)
		match t:
			MazeData.Cell.VOID:
				pass
			MazeData.Cell.WALL:
				_add_wall(pos, local)
			MazeData.Cell.FLOOR:
				_add_floor(pos, local)
			MazeData.Cell.SHARD:
				_add_floor(pos, local)
				if not skip_shards.has(pos):
					_add_shard(pos, local)
			MazeData.Cell.AXIS:
				_add_floor(pos, local, MazeData.COL_AXIS_TOP)
				_add_ring(local, MazeData.COL_AXIS, 0.9, 1.4)
				axis_cells.append(pos)
			MazeData.Cell.FLIP:
				_add_floor(pos, local, MazeData.COL_FLIP_TOP)
				_add_ring(local, MazeData.COL_FLIP, 1.2, 0.0)
				_add_flip_icon(local)
				flip_cells.append(pos)
			MazeData.Cell.EXIT:
				_add_floor(pos, local, MazeData.COL_EXIT_TOP)
				_add_ring(local, MazeData.COL_EXIT, -0.8, 2.0)
				exit_cell = pos
			MazeData.Cell.DOOR:
				_add_floor(pos, local)
				_add_door(pos, local, c["req"], orient)
	_update_door_states(orient)

func _clear() -> void:
	for ch in get_children():
		ch.queue_free()

func _add_floor(pos: Vector2i, local: Vector3, color: Color = MazeData.COL_FLOOR) -> void:
	var b: Block = BlockScene.instantiate()
	var chk := (pos.x + pos.y) % 2 == 1
	b.position = Vector3(local.x, 0.0, local.z)
	add_child(b)
	b.setup(Vector3(MazeData.TILE, MazeData.FLOOR_H, MazeData.TILE), color if not chk else color.darkened(0.04), 0.0)

func _add_wall(pos: Vector2i, local: Vector3) -> void:
	var b: Block = BlockScene.instantiate()
	b.position = Vector3(local.x, 0.0, local.z)
	add_child(b)
	b.setup(Vector3(MazeData.TILE, MazeData.WALL_H + MazeData.FLOOR_H, MazeData.TILE), MazeData.COL_WALL, MazeData.WALL_H)
	walls.append(b)

func _add_shard(pos: Vector2i, local: Vector3) -> void:
	var s: Shard = ShardScene.instantiate()
	s.position = local
	add_child(s)
	shards[pos] = s

func _add_door(pos: Vector2i, local: Vector3, req: int, orient: int) -> void:
	var d: Door = DoorScene.instantiate()
	d.position = local
	add_child(d)
	d.setup(req, orient == req)
	doors[pos] = d

func _add_ring(local: Vector3, color: Color, speed: float, y: float) -> void:
	var r: Spin = RingScene.instantiate()
	r.position = Vector3(local.x, 0.15 + y * 0.0, local.z)
	r.scale = Vector3(0.85, 0.85, 0.85)
	r.speed = speed
	add_child(r)
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = 1.1
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color.a = 0.9
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	r.material_override = m

func _add_flip_icon(local: Vector3) -> void:
	var lbl := Label3D.new()
	lbl.text = "⇅"
	lbl.font_size = 90
	lbl.pixel_size = 0.006
	lbl.modulate = MazeData.COL_FLIP
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.position = Vector3(local.x, 0.5, local.z)
	add_child(lbl)

func _update_door_states(orient: int) -> void:
	for pos in doors:
		var d: Door = doors[pos]
		d.set_open(orient == d.req, false)

func refresh_doors(orient: int) -> Array:
	# 旋转结束后调用; 返回刚刚"打开"的门坐标(供音效/粒子)
	var opened: Array = []
	for pos in doors:
		var d: Door = doors[pos]
		var now_open: bool = orient == d.req
		if now_open and not d.is_open:
			opened.append(pos)
		d.set_open(now_open, true)
	return opened

func collect_shard(pos: Vector2i) -> bool:
	if shards.has(pos):
		var s: Shard = shards[pos]
		shards.erase(pos)
		s.collect()
		return true
	return false

func remaining_shards() -> int:
	return shards.size()

func mark_hint(cell: Vector2i) -> void:
	var local := MazeData.grid_to_local(cell, size)
	var r: Spin = RingScene.instantiate()
	r.position = Vector3(local.x, 0.22, local.z)
	r.scale = Vector3(0.9, 0.9, 0.9)
	r.speed = 3.0
	add_child(r)
	var m := StandardMaterial3D.new()
	m.albedo_color = MazeData.COL_SHARD
	m.emission_enabled = true
	m.emission = MazeData.COL_SHARD
	m.emission_energy_multiplier = 1.6
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	r.material_override = m
	get_tree().create_timer(2.2).timeout.connect(func():
		if is_instance_valid(r): r.queue_free())

# ---- 修复①: 每帧遮挡淡出 (相机→玩家连线前、屏幕包围盒重叠的墙降到 ~0.25) ----
func _process(delta: float) -> void:
	if camera == null or player == null or walls.is_empty():
		return
	if not is_instance_valid(player):
		return
	var cam_pos := camera.global_position
	var pw := player.global_position
	var player_dist := cam_pos.distance_to(pw)
	if not camera.is_position_in_frustum(pw):
		return
	var p_screen := camera.unproject_position(pw)
	var vp := camera.get_viewport().get_visible_rect().size
	var thresh := vp.x * 0.055
	for w in walls:
		if not is_instance_valid(w):
			continue
		var wp := w.global_position
		var target := 1.0
		if cam_pos.distance_to(wp) < player_dist - 0.3:
			if camera.is_position_in_frustum(wp):
				var ws := camera.unproject_position(wp)
				if ws.distance_to(p_screen) < thresh:
					target = 0.25
		w.fade_to(target, delta)
