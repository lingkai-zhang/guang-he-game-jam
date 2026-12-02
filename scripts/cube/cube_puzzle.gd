extends Node3D

signal scene_ready

enum Phase {
	INTRO,
	RETURN_BRIDGE,
	FIND_RUNES,
	FINISHED,
}

@export_category("Orbit controls")
@export_range(0.05, 1.5, 0.01) var yaw_sensitivity := 0.26
@export_range(0.05, 1.5, 0.01) var pitch_sensitivity := 0.22
@export_range(1.0, 45.0, 1.0) var pitch_min_degrees := 12.0
@export_range(45.0, 88.0, 1.0) var pitch_max_degrees := 72.0
@export_range(1.0, 30.0, 0.1) var rotation_response := 12.0
@export_range(4.0, 24.0, 0.1) var zoom_min := 8.0
@export_range(4.0, 24.0, 0.1) var zoom_max := 17.0

@export_category("Puzzle tuning")
@export_range(8.0, 90.0, 1.0) var bridge_tolerance_pixels := 20.0
@export_range(8.0, 90.0, 1.0) var guide_tolerance_pixels := 12.0
@export_range(6.0, 45.0, 1.0) var rune_echo_tolerance_pixels := 18.0
@export_range(40.0, 180.0, 1.0) var click_tolerance_pixels := 105.0
@export_range(0.0, 60.0, 1.0) var idle_hint_seconds := 24.0

@onready var camera: Camera3D = $Camera3D
@onready var cube_rig: Node3D = $CubeRig
@onready var bridge_assembly: Node3D = $CubeRig/Mechanisms/BridgeAssembly
@onready var final_gate: Node3D = $CubeRig/Mechanisms/FinalGate
@onready var gate_left: MeshInstance3D = $CubeRig/Mechanisms/FinalGate/LeftDoor
@onready var gate_right: MeshInstance3D = $CubeRig/Mechanisms/FinalGate/RightDoor
@onready var gate_rune: MeshInstance3D = $CubeRig/Mechanisms/FinalGate/Rune
@onready var paper_bird: Node3D = $CubeRig/Mechanisms/PaperBird
@onready var bridge_probe_a: Marker3D = $CubeRig/Markers/BridgeProbeA
@onready var bridge_probe_b: Marker3D = $CubeRig/Markers/BridgeProbeB
@onready var bridge_guide_a: Marker3D = $CubeRig/Markers/BridgeGuideA
@onready var bridge_guide_b: Marker3D = $CubeRig/Markers/BridgeGuideB
@onready var bridge_spark_a: MeshInstance3D = $CubeRig/Markers/BridgeProbeA/Spark
@onready var bridge_spark_b: MeshInstance3D = $CubeRig/Markers/BridgeProbeB/Spark
@onready var bridge_guide_spark_a: MeshInstance3D = $CubeRig/Markers/BridgeGuideA/Spark
@onready var bridge_guide_spark_b: MeshInstance3D = $CubeRig/Markers/BridgeGuideB/Spark
@onready var rune_echo_a: Marker3D = $CubeRig/Markers/RuneEchoA
@onready var rune_echo_b: Marker3D = $CubeRig/Markers/RuneEchoB
@onready var rune_echo_c: Marker3D = $CubeRig/Markers/RuneEchoC
@onready var hud = $HUD

var phase := Phase.INTRO
var busy := false
var bridge_locked := false
var bridge_ready := false
var bridge_distance := 1000.0
var runes_found := 0

var _rune_nodes: Array[MeshInstance3D] = []
var _rune_scales: Array[Vector3] = []
var _rune_active: Array[bool] = [false, false, false]
var _rune_ready: Array[bool] = [false, false, false]
var _rune_echoes: Array[Marker3D] = []
var _rune_echo_sparks: Array[MeshInstance3D] = []
var _yaw_target := deg_to_rad(44.0)
var _pitch_target := deg_to_rad(30.0)
var _yaw_current := _yaw_target
var _pitch_current := _pitch_target
var _dragging_view := false
var _pointer_active := false
var _pointer_start := Vector2.ZERO
var _pointer_last := Vector2.ZERO
var _hover_position := Vector2.ZERO
var _pointer_moved := false
var _seconds_since_action := 0.0
var _bridge_cue_played := false
var _hints_given := 0
var _elapsed := 0.0
var _base_bird_position := Vector3.ZERO
var _camera_target := Vector3(0.0, 0.15, 0.0)
var _camera_distance := 14.0
var _sfx := Sfx.new()


func _ready() -> void:
	add_child(_sfx)
	_camera_distance = camera.position.distance_to(_camera_target)
	cube_rig.quaternion = Quaternion.IDENTITY
	_update_camera_orbit()
	bridge_assembly.visible = false
	paper_bird.visible = false
	_base_bird_position = paper_bird.position
	_rune_nodes = [
		$CubeRig/FrontWorld/Typewriter,
		$CubeRig/RightWorld/Gear,
		$CubeRig/BackWorld/Train,
	]
	_rune_echoes = [rune_echo_a, rune_echo_b, rune_echo_c]
	for echo in _rune_echoes:
		echo.visible = false
		_rune_echo_sparks.append(echo.get_node("Spark"))
	_setup_stencil_windows()
	_setup_runes()
	hud.build()
	hud.start_pressed.connect(_start)
	hud.hint_pressed.connect(_show_hint)
	hud.replay_pressed.connect(_replay)
	hud.show_title()
	_apply_static_glow()
	scene_ready.emit()


func _process(delta: float) -> void:
	_elapsed += delta
	_seconds_since_action += delta
	var response := 1.0 - exp(-rotation_response * delta)
	_yaw_current = lerp_angle(_yaw_current, _yaw_target, response)
	_pitch_current = lerpf(_pitch_current, _pitch_target, response)
	_update_camera_orbit()
	_animate_world()

	if phase == Phase.RETURN_BRIDGE and not busy:
		_update_bridge_state()
	elif phase == Phase.FIND_RUNES and not busy:
		_update_rune_echoes()

	if phase in [Phase.RETURN_BRIDGE, Phase.FIND_RUNES] and not busy:
		_update_hover_cursor()

	if _seconds_since_action > idle_hint_seconds and phase in [Phase.RETURN_BRIDGE, Phase.FIND_RUNES]:
		_show_hint()
		_seconds_since_action = 0.0


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_R:
				_reset_view()
			KEY_H:
				_show_hint()
			KEY_ENTER, KEY_SPACE:
				if phase == Phase.INTRO:
					_start()
				else:
					_try_click(get_viewport().get_visible_rect().size * 0.5)
			KEY_ESCAPE:
				_reset_view()
		return

	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			_zoom(-0.55)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			_zoom(0.55)
		elif event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_pointer_down(event.position)
			else:
				_pointer_up(event.position)
	elif event is InputEventMouseMotion:
		_hover_position = event.position
		if _pointer_active:
			_pointer_move(event.position)
	elif event is InputEventScreenTouch:
		if event.pressed:
			_pointer_down(event.position)
		else:
			_pointer_up(event.position)
	elif event is InputEventScreenDrag and _pointer_active:
		_pointer_move(event.position)


func _pointer_down(screen_position: Vector2) -> void:
	if phase == Phase.INTRO or phase == Phase.FINISHED or busy:
		return
	_pointer_active = true
	_pointer_start = screen_position
	_pointer_last = screen_position
	_hover_position = screen_position
	_pointer_moved = false
	_dragging_view = true
	_seconds_since_action = 0.0
	Input.set_default_cursor_shape(Input.CURSOR_DRAG)


func _pointer_move(screen_position: Vector2) -> void:
	if not _dragging_view:
		return
	var relative := screen_position - _pointer_last
	_pointer_last = screen_position
	_hover_position = screen_position
	if screen_position.distance_to(_pointer_start) > 7.0:
		_pointer_moved = true
	_yaw_target -= deg_to_rad(relative.x * yaw_sensitivity)
	_pitch_target = clampf(
		_pitch_target + deg_to_rad(relative.y * pitch_sensitivity),
		deg_to_rad(pitch_min_degrees),
		deg_to_rad(pitch_max_degrees)
	)


func _pointer_up(screen_position: Vector2) -> void:
	if not _pointer_active:
		return
	if not _pointer_moved:
		_try_click(screen_position)
	_pointer_active = false
	_dragging_view = false
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)


func _try_click(screen_position: Vector2) -> void:
	if phase == Phase.RETURN_BRIDGE and bridge_ready:
		var a := camera.unproject_position(bridge_probe_a.global_position)
		var b := camera.unproject_position(bridge_probe_b.global_position)
		if screen_position.distance_to(a.lerp(b, 0.5)) <= click_tolerance_pixels:
			_solve_bridge()
			return

	if phase == Phase.FIND_RUNES:
		for i in _rune_nodes.size():
			if _rune_active[i] or not _rune_is_facing_camera(i):
				continue
			var screen_point := camera.unproject_position(_rune_nodes[i].global_position)
			if screen_position.distance_to(screen_point) <= click_tolerance_pixels:
				if _rune_ready[i]:
					_activate_rune(i)
				else:
					_sfx.block()
					hud.show_toast("机关还没有回应。让铜色机关与青色回声在画面中重合。", 2.8)
				return

	_sfx.block()


func _start() -> void:
	if phase != Phase.INTRO:
		return
	phase = Phase.RETURN_BRIDGE
	_seconds_since_action = 0.0
	hud.begin_game()
	hud.set_chapter(
		"第一折  ·  接桥",
		"转动视界，让两段断桥在画面中接上。",
		"金色接点与青色刻痕需同时重合，然后点击接缝"
	)
	hud.show_toast("先找会同时重合的金色接点。", 3.2)
	_sfx.flip()


func _update_bridge_state() -> void:
	var edge_distance := _projected_distance(bridge_probe_a, bridge_probe_b)
	var notch_distance := _projected_distance(bridge_guide_a, bridge_guide_b)
	bridge_distance = maxf(edge_distance, notch_distance)
	bridge_ready = edge_distance <= bridge_tolerance_pixels and notch_distance <= guide_tolerance_pixels
	if bridge_ready and not _bridge_cue_played:
		_sfx.shard()
		_bridge_cue_played = true
	elif not bridge_ready:
		_bridge_cue_played = false
	bridge_assembly.visible = bridge_ready or bridge_locked
	var closeness := clampf(1.0 - bridge_distance / 260.0, 0.0, 1.0)
	_pulse_spark(bridge_spark_a, closeness, 0.0)
	_pulse_spark(bridge_spark_b, closeness, 0.75)
	_pulse_spark(bridge_guide_spark_a, closeness, 1.5)
	_pulse_spark(bridge_guide_spark_b, closeness, 2.25)
	hud.set_resonance(closeness, bridge_ready, "两段断桥相接 · 点击接缝")


func _solve_bridge() -> void:
	if busy:
		return
	busy = true
	bridge_locked = true
	bridge_assembly.visible = true
	_sfx.door()
	hud.lock_resonance()
	for child in bridge_assembly.get_children():
		if child is MeshInstance3D:
			var original_scale: Vector3 = child.get_meta("original_scale", child.scale)
			child.scale = original_scale * 0.05
			var tween := create_tween()
			tween.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			tween.tween_property(child, "scale", original_scale, 0.55)
	await get_tree().create_timer(1.45).timeout
	phase = Phase.FIND_RUNES
	busy = false
	_seconds_since_action = 0.0
	hud.release_resonance()
	_update_rune_hud()
	hud.show_toast("桥连上了。让铜色机关与青色回声重合，门印才会醒来。", 4.2)


func _setup_runes() -> void:
	for rune in _rune_nodes:
		_rune_scales.append(rune.scale)
		var material := rune.material_override.duplicate() as BaseMaterial3D
		material.albedo_color = Color("#795530")
		material.emission_enabled = true
		material.emission = Color("#a56528")
		material.emission_energy_multiplier = 0.35
		rune.material_override = material


func _activate_rune(index: int) -> void:
	if _rune_active[index] or busy:
		return
	_rune_active[index] = true
	runes_found += 1
	_seconds_since_action = 0.0
	var rune := _rune_nodes[index]
	var material := rune.material_override.duplicate() as BaseMaterial3D
	material.albedo_color = Color("#ffd477")
	material.emission_enabled = true
	material.emission = Color("#ffc14f")
	material.emission_energy_multiplier = 4.0
	rune.material_override = material
	_rune_ready[index] = false
	_rune_echoes[index].visible = false
	var tween := create_tween()
	tween.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(rune, "scale", _rune_scales[index] * 1.35, 0.22)
	tween.tween_property(rune, "scale", _rune_scales[index], 0.38)
	_sfx.shard()
	_update_rune_hud()
	if runes_found >= 3:
		_open_gate()


func _update_rune_hud() -> void:
	hud.set_chapter(
		"第二折  ·  门印",
		"让三枚旧印记找到彼此的影子。",
		"已唤醒 %d / 3  ·  转动视界，让机关与青色回声重合后再点击" % runes_found
	)
	hud.show_toast("印记亮起：%d / 3" % runes_found, 2.2)


func _update_rune_echoes() -> void:
	var nearest_distance := 1000.0
	var any_ready := false
	for i in _rune_nodes.size():
		if _rune_active[i] or not _rune_is_facing_camera(i):
			_rune_ready[i] = false
			_rune_echoes[i].visible = false
			continue

		_rune_echoes[i].visible = true
		var distance := _projected_distance(_rune_nodes[i], _rune_echoes[i])
		nearest_distance = minf(nearest_distance, distance)
		_rune_ready[i] = distance <= rune_echo_tolerance_pixels
		any_ready = any_ready or _rune_ready[i]
		var closeness := clampf(1.0 - distance / 240.0, 0.0, 1.0)
		var pulse := 1.0 + sin(_elapsed * 4.8 + i * 1.7) * 0.13 * closeness
		var spark := _rune_echo_sparks[i]
		var base_scale: Vector3 = spark.get_meta("base_scale", spark.scale)
		spark.scale = base_scale * pulse

	var closeness := clampf(1.0 - nearest_distance / 240.0, 0.0, 1.0)
	hud.set_resonance(
		closeness,
		any_ready,
		"回声重合 · 点击机关" if any_ready else "让铜色机关与青色回声重合"
	)


func _open_gate() -> void:
	if busy:
		return
	busy = true
	_sfx.win()
	hud.show_toast("三道印记连成了一条路。", 2.8)
	await get_tree().create_timer(0.65).timeout
	var left_end := gate_left.position + Vector3(-0.72, 0.0, 0.0)
	var right_end := gate_right.position + Vector3(0.72, 0.0, 0.0)
	var door_tween := create_tween()
	door_tween.set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	door_tween.tween_property(gate_left, "position", left_end, 1.1)
	door_tween.parallel().tween_property(gate_right, "position", right_end, 1.1)
	door_tween.parallel().tween_property(gate_left, "rotation:y", -0.85, 1.1)
	door_tween.parallel().tween_property(gate_right, "rotation:y", 0.85, 1.1)
	await door_tween.finished
	paper_bird.visible = true
	paper_bird.scale = Vector3.ONE * 0.05
	var bird_tween := create_tween()
	bird_tween.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	bird_tween.tween_property(paper_bird, "scale", Vector3.ONE, 0.7)
	bird_tween.tween_property(
		paper_bird,
		"position",
		_base_bird_position + Vector3(0.4, 4.8, -0.5),
		2.8
	).set_trans(Tween.TRANS_SINE)
	bird_tween.parallel().tween_property(paper_bird, "rotation:y", TAU, 2.8)
	await get_tree().create_timer(2.3).timeout
	phase = Phase.FINISHED
	busy = false
	hud.show_complete()


func _rune_is_facing_camera(index: int) -> bool:
	match index:
		0:
			return camera.global_position.z > 5.0
		1:
			return camera.global_position.x > 5.0
		2:
			return camera.global_position.z < -5.0
	return false


func _update_hover_cursor() -> void:
	if _pointer_active:
		return
	var hovering := false
	if phase == Phase.RETURN_BRIDGE and bridge_ready:
		var a := camera.unproject_position(bridge_probe_a.global_position)
		var b := camera.unproject_position(bridge_probe_b.global_position)
		hovering = _hover_position.distance_to(a.lerp(b, 0.5)) <= click_tolerance_pixels
	elif phase == Phase.FIND_RUNES:
		for i in _rune_nodes.size():
			if _rune_active[i] or not _rune_is_facing_camera(i):
				continue
			if _hover_position.distance_to(camera.unproject_position(_rune_nodes[i].global_position)) <= click_tolerance_pixels:
				hovering = true
				break
	Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND if hovering else Input.CURSOR_ARROW)


func _projected_distance(a: Node3D, b: Node3D) -> float:
	return camera.unproject_position(a.global_position).distance_to(
		camera.unproject_position(b.global_position)
	)


func _pulse_spark(spark: MeshInstance3D, closeness: float, offset: float) -> void:
	var pulse := 1.0 + sin(_elapsed * 5.0 + offset * PI) * 0.14 * closeness
	var base_scale: Vector3 = spark.get_meta("base_scale", Vector3.ONE * 0.14)
	spark.scale = base_scale * (0.72 + closeness * 0.5) * pulse


func _animate_world() -> void:
	if phase == Phase.RETURN_BRIDGE and bridge_ready:
		bridge_assembly.position.y = sin(_elapsed * 7.0) * 0.025
	elif bridge_locked:
		bridge_assembly.position.y = 0.0
	if is_instance_valid(gate_rune):
		gate_rune.rotation.y = sin(_elapsed * 0.8) * 0.08
	for i in _rune_nodes.size():
		if _rune_active[i]:
			var pulse := 1.0 + sin(_elapsed * 3.2 + i) * 0.06
			_rune_nodes[i].scale = _rune_scales[i] * pulse


func _reset_view() -> void:
	_yaw_target = deg_to_rad(44.0)
	_pitch_target = deg_to_rad(30.0)
	_camera_distance = 14.0
	_update_camera_orbit()
	_sfx.rotate()


func _zoom(delta: float) -> void:
	_camera_distance = clampf(_camera_distance + delta, zoom_min, zoom_max)
	_update_camera_orbit()


func _update_camera_orbit() -> void:
	var direction := Vector3(
		sin(_yaw_current) * cos(_pitch_current),
		sin(_pitch_current),
		cos(_yaw_current) * cos(_pitch_current)
	).normalized()
	camera.position = _camera_target + direction * _camera_distance
	camera.look_at(_camera_target, Vector3.UP)


func _show_hint() -> void:
	if phase == Phase.INTRO or phase == Phase.FINISHED:
		return
	_hints_given += 1
	if phase == Phase.RETURN_BRIDGE:
		if bridge_distance < 120.0:
			hud.show_toast("快到了。让四个发光点两两重合，再点击接缝。")
		else:
			hud.show_toast("慢慢绕着立方体转向侧面，留意桥两端的金色接点。")
	elif phase == Phase.FIND_RUNES:
		if runes_found == 0:
			hud.show_toast("机关会被窗口遮住，青色回声不会。先让两者在屏幕上合成一个点。")
		else:
			hud.show_toast("还差 %d 枚。继续转动视界，寻找下一枚铜色机关与青色回声。" % (3 - runes_found))


func _apply_static_glow() -> void:
	bridge_spark_a.set_meta("base_scale", bridge_spark_a.scale)
	bridge_spark_b.set_meta("base_scale", bridge_spark_b.scale)
	bridge_guide_spark_a.set_meta("base_scale", bridge_guide_spark_a.scale)
	bridge_guide_spark_b.set_meta("base_scale", bridge_guide_spark_b.scale)
	for spark in _rune_echo_sparks:
		spark.set_meta("base_scale", spark.scale)
	for child in bridge_assembly.get_children():
		if child is MeshInstance3D:
			child.set_meta("original_scale", child.scale)


func _setup_stencil_windows() -> void:
	var rooms := {
		"FrontWorld": 1,
		"RightWorld": 2,
		"BackWorld": 3,
		"LeftWorld": 4,
		"TopWorld": 5,
	}
	for room_name: String in rooms:
		_apply_stencil_to_group(cube_rig.get_node(room_name), rooms[room_name])

	var mask_mesh := QuadMesh.new()
	mask_mesh.size = Vector2(3.96, 3.96)
	var mask_specs := [
		[Vector3(0, 0, 2.015), Vector3.ZERO, 1],
		[Vector3(2.015, 0, 0), Vector3(0, 90, 0), 2],
		[Vector3(0, 0, -2.015), Vector3(0, 180, 0), 3],
		[Vector3(-2.015, 0, 0), Vector3(0, -90, 0), 4],
		[Vector3(0, 2.015, 0), Vector3(-90, 0, 0), 5],
	]
	var mask_root := Node3D.new()
	mask_root.name = "StencilWindows"
	cube_rig.add_child(mask_root)
	for spec in mask_specs:
		var mask := MeshInstance3D.new()
		mask.name = "Mask%d" % spec[2]
		mask.mesh = mask_mesh
		mask.position = spec[0]
		mask.rotation_degrees = spec[1]
		mask.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mask.material_override = _make_stencil_mask_material(spec[2])
		mask_root.add_child(mask)

	_apply_stencil_to_group(bridge_assembly, 1)
	_apply_stencil_to_group(final_gate, 3)
	_apply_stencil_to_group(paper_bird, 3)


func _apply_stencil_to_group(group: Node, reference: int) -> void:
	for child in group.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := child as MeshInstance3D
		var source := mesh_instance.material_override
		if source is BaseMaterial3D:
			var material := (source as BaseMaterial3D).duplicate() as BaseMaterial3D
			material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			material.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_ALWAYS
			material.stencil_mode = BaseMaterial3D.STENCIL_MODE_CUSTOM
			material.stencil_flags = BaseMaterial3D.STENCIL_FLAG_READ
			material.stencil_compare = BaseMaterial3D.STENCIL_COMPARE_EQUAL
			material.stencil_reference = reference
			material.render_priority = 2 if _is_wall_decal(mesh_instance.name) else 1
			mesh_instance.material_override = material


func _is_wall_decal(node_name: String) -> bool:
	return node_name in [
		"PosterFrame", "PosterInset", "PosterMarkA", "PosterMarkB",
		"RoundWindow", "RoundWindowFill", "BackPanelA", "BackPanelB",
		"ControlDotA", "ControlDotB", "BackWindow", "BackWindowGlow",
		"WallPicture", "WallPictureInset", "GreenhouseFrame",
	]


func _make_stencil_mask_material(reference: int) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	material.albedo_color = Color(1, 1, 1, 0)
	material.stencil_mode = BaseMaterial3D.STENCIL_MODE_CUSTOM
	material.stencil_flags = BaseMaterial3D.STENCIL_FLAG_WRITE
	material.stencil_compare = BaseMaterial3D.STENCIL_COMPARE_ALWAYS
	material.stencil_reference = reference
	material.render_priority = 0
	return material


func _replay() -> void:
	get_tree().reload_current_scene()
