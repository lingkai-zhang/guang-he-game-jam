extends Node3D

signal scene_ready

enum Phase {
	INTRO,
	RETURN_BRIDGE,
	THREE_WINDOWS,
	FINISHED,
}

@export_category("Free rotation")
@export_range(0.05, 1.5, 0.01) var yaw_sensitivity := 0.26
@export_range(0.05, 1.5, 0.01) var pitch_sensitivity := 0.22
@export_range(1.0, 45.0, 1.0) var pitch_min_degrees := 12.0
@export_range(45.0, 88.0, 1.0) var pitch_max_degrees := 72.0
@export_range(1.0, 30.0, 0.1) var rotation_response := 12.0
@export_range(4.0, 24.0, 0.1) var zoom_min := 8.0
@export_range(4.0, 24.0, 0.1) var zoom_max := 17.0

@export_category("Puzzle tuning")
@export_range(8.0, 90.0, 1.0) var bridge_tolerance_pixels := 20.0
@export_range(8.0, 90.0, 1.0) var beam_tolerance_pixels := 16.0
@export_range(8.0, 90.0, 1.0) var guide_tolerance_pixels := 12.0
@export_range(8.0, 90.0, 1.0) var beam_guide_tolerance_pixels := 16.0
@export_range(40.0, 180.0, 1.0) var click_tolerance_pixels := 105.0
@export_range(0.0, 60.0, 1.0) var idle_hint_seconds := 24.0

@onready var camera: Camera3D = $Camera3D
@onready var cube_rig: Node3D = $CubeRig
@onready var bridge_assembly: Node3D = $CubeRig/Mechanisms/BridgeAssembly
@onready var moon_facing: Node3D = $CubeRig/Mechanisms/MoonFacing
@onready var moon_arm: Node3D = $CubeRig/Mechanisms/MoonFacing/MoonOrbit
@onready var moon: Node3D = $CubeRig/Mechanisms/MoonFacing/MoonOrbit/Moon
@onready var light_beam: Node3D = $CubeRig/Mechanisms/LightBeam
@onready var light_pillar: MeshInstance3D = $CubeRig/Mechanisms/LightBeam/Pillar
@onready var final_gate: Node3D = $CubeRig/Mechanisms/FinalGate
@onready var gate_left: MeshInstance3D = $CubeRig/Mechanisms/FinalGate/LeftDoor
@onready var gate_right: MeshInstance3D = $CubeRig/Mechanisms/FinalGate/RightDoor
@onready var paper_bird: Node3D = $CubeRig/Mechanisms/PaperBird
@onready var bridge_probe_a: Marker3D = $CubeRig/Markers/BridgeProbeA
@onready var bridge_probe_b: Marker3D = $CubeRig/Markers/BridgeProbeB
@onready var bridge_guide_a: Marker3D = $CubeRig/Markers/BridgeGuideA
@onready var bridge_guide_b: Marker3D = $CubeRig/Markers/BridgeGuideB
@onready var beam_source: Marker3D = $CubeRig/Markers/BeamSource
@onready var beam_target: Marker3D = $CubeRig/Markers/BeamTarget
@onready var beam_guide_target: Marker3D = $CubeRig/Markers/BeamGuideTarget
@onready var moon_guide: Marker3D = $CubeRig/Mechanisms/MoonFacing/MoonOrbit/Moon/MoonGuide
@onready var bridge_spark_a: MeshInstance3D = $CubeRig/Markers/BridgeProbeA/Spark
@onready var bridge_spark_b: MeshInstance3D = $CubeRig/Markers/BridgeProbeB/Spark
@onready var bridge_guide_spark_a: MeshInstance3D = $CubeRig/Markers/BridgeGuideA/Spark
@onready var bridge_guide_spark_b: MeshInstance3D = $CubeRig/Markers/BridgeGuideB/Spark
@onready var beam_guide_mark: MeshInstance3D = $CubeRig/Markers/BeamGuideTarget/GuideMark
@onready var moon_guide_spark: MeshInstance3D = $CubeRig/Mechanisms/MoonFacing/MoonOrbit/Moon/MoonGuide/GuideSpark
@onready var gate_rune: MeshInstance3D = $CubeRig/Mechanisms/FinalGate/Rune
@onready var hud = $HUD

var phase := Phase.INTRO
var busy := false
var bridge_locked := false
var beam_locked := false
var bridge_ready := false
var beam_ready := false
var bridge_distance := 1000.0
var beam_distance := 1000.0
var _bridge_cue_played := false
var _beam_cue_played := false

var _yaw_target := deg_to_rad(44.0)
var _pitch_target := deg_to_rad(30.0)
var _yaw_current := _yaw_target
var _pitch_current := _pitch_target
var _moon_angle_target := 2.15
var _moon_angle_current := _moon_angle_target
var _dragging_view := false
var _dragging_moon := false
var _pointer_active := false
var _pointer_start := Vector2.ZERO
var _pointer_last := Vector2.ZERO
var _pointer_moved := false
var _seconds_since_action := 0.0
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
	light_beam.visible = false
	paper_bird.visible = false
	_base_bird_position = paper_bird.position
	_setup_stencil_windows()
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
	_moon_angle_current = lerp_angle(_moon_angle_current, _moon_angle_target, 1.0 - exp(-12.0 * delta))
	_update_camera_orbit()
	_update_moon_facing()
	moon_arm.rotation.y = _moon_angle_current
	_animate_world()

	if phase == Phase.RETURN_BRIDGE and not busy:
		_update_bridge_state()
	elif phase == Phase.THREE_WINDOWS and not busy:
		_update_beam_state()

	if _seconds_since_action > idle_hint_seconds and phase in [Phase.RETURN_BRIDGE, Phase.THREE_WINDOWS]:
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
	elif event is InputEventMouseMotion and _pointer_active:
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
	_pointer_moved = false
	_dragging_moon = phase == Phase.THREE_WINDOWS and _pointer_near_moon(screen_position, 95.0)
	_dragging_view = not _dragging_moon
	_seconds_since_action = 0.0
	Input.set_default_cursor_shape(Input.CURSOR_DRAG)


func _pointer_move(screen_position: Vector2) -> void:
	var relative := screen_position - _pointer_last
	_pointer_last = screen_position
	if screen_position.distance_to(_pointer_start) > 7.0:
		_pointer_moved = true
	if _dragging_moon:
		_moon_angle_target = wrapf(_moon_angle_target - relative.x * 0.011, -PI, PI)
	elif _dragging_view:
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
	_dragging_moon = false
	_dragging_view = false
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)


func _try_click(screen_position: Vector2) -> void:
	if phase == Phase.RETURN_BRIDGE and bridge_ready:
		var a := camera.unproject_position(bridge_probe_a.global_position)
		var b := camera.unproject_position(bridge_probe_b.global_position)
		if screen_position.distance_to(a.lerp(b, 0.5)) <= click_tolerance_pixels:
			_solve_bridge()
			return
	if phase == Phase.THREE_WINDOWS and beam_ready:
		if screen_position.distance_to(camera.unproject_position(beam_target.global_position)) <= click_tolerance_pixels:
			_solve_final()
			return
	_sfx.block()


func _start() -> void:
	if phase != Phase.INTRO:
		return
	phase = Phase.RETURN_BRIDGE
	_seconds_since_action = 0.0
	hud.begin_game()
	hud.set_chapter("第一面", "桥的另一端，不在这面。", "拖动旋转  ·  滚轮缩放  ·  点击发光处")
	hud.show_toast("先找两枚会同时重合的金色火花。", 3.5)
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
	hud.set_resonance(closeness, bridge_ready, "两段影子相接 · 点击接缝")


func _update_beam_state() -> void:
	var line_error := _beam_line_error()
	var guide_error := _projected_distance(moon_guide, beam_guide_target)
	beam_distance = maxf(line_error, guide_error)
	beam_ready = line_error <= beam_tolerance_pixels and guide_error <= beam_guide_tolerance_pixels
	if beam_ready and not _beam_cue_played:
		_sfx.shard()
		_beam_cue_played = true
	elif not beam_ready:
		_beam_cue_played = false
	light_beam.visible = beam_ready or beam_locked
	var closeness := clampf(1.0 - beam_distance / 210.0, 0.0, 1.0)
	_pulse_spark(beam_guide_mark, closeness, 0.4)
	_pulse_spark(moon_guide_spark, closeness, 1.4)
	hud.set_resonance(closeness, beam_ready, "三扇窗连成一线 · 点击门锁")
	if light_beam.visible:
		_update_beam_transform()


func _solve_bridge() -> void:
	if busy:
		return
	busy = true
	bridge_locked = true
	bridge_assembly.visible = true
	_sfx.door()
	hud.set_resonance(1.0, true, "桥记住了这个角度")
	hud.lock_resonance()
	for child in bridge_assembly.get_children():
		if child is MeshInstance3D:
			var original_scale: Vector3 = child.get_meta("original_scale", child.scale)
			if not child.has_meta("original_scale"):
				child.set_meta("original_scale", child.scale)
			child.scale = original_scale * 0.05
			var tween := create_tween()
			tween.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			tween.tween_property(child, "scale", original_scale, 0.55)
	await get_tree().create_timer(1.45).timeout
	phase = Phase.THREE_WINDOWS
	busy = false
	_seconds_since_action = 0.0
	hud.set_chapter("第二面", "月亮也要找自己的路。", "按住月亮并左右拖动，像转动表盘")
	hud.show_toast("光路和月亮旁的暗刻必须同时对齐。", 3.8)
	hud.release_resonance()


func _solve_final() -> void:
	if busy:
		return
	busy = true
	beam_locked = true
	_sfx.win()
	_update_beam_transform()
	hud.lock_resonance()
	var left_end := gate_left.position + Vector3(-0.72, 0.0, 0.0)
	var right_end := gate_right.position + Vector3(0.72, 0.0, 0.0)
	var door_tween := create_tween()
	door_tween.set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	door_tween.tween_property(gate_left, "position", left_end, 1.2)
	door_tween.parallel().tween_property(gate_right, "position", right_end, 1.2)
	door_tween.parallel().tween_property(gate_left, "rotation:y", -0.85, 1.2)
	door_tween.parallel().tween_property(gate_right, "rotation:y", 0.85, 1.2)
	await door_tween.finished
	paper_bird.visible = true
	paper_bird.scale = Vector3.ONE * 0.05
	var bird_tween := create_tween()
	bird_tween.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	bird_tween.tween_property(paper_bird, "scale", Vector3.ONE, 0.75)
	bird_tween.tween_property(paper_bird, "position", _base_bird_position + Vector3(0.4, 4.8, -0.5), 2.8).set_trans(Tween.TRANS_SINE)
	bird_tween.parallel().tween_property(paper_bird, "rotation:y", TAU, 2.8)
	await get_tree().create_timer(2.4).timeout
	phase = Phase.FINISHED
	busy = false
	hud.show_complete()


func _beam_line_error() -> float:
	var a := camera.unproject_position(beam_source.global_position)
	var b := camera.unproject_position(beam_target.global_position)
	var m := camera.unproject_position(moon.global_position)
	var ab := b - a
	var length_squared := ab.length_squared()
	if length_squared < 1.0:
		return 1000.0
	var t := clampf((m - a).dot(ab) / length_squared, 0.0, 1.0)
	if t < 0.12 or t > 0.88:
		return 1000.0
	var closest := a + ab * t
	return m.distance_to(closest)


func _update_beam_transform() -> void:
	var a: Vector3 = beam_source.position
	var b: Vector3 = beam_target.position
	var direction := b - a
	if direction.length_squared() < 0.001:
		return
	light_pillar.position = a.lerp(b, 0.5)
	light_pillar.quaternion = Quaternion(Vector3.UP, direction.normalized())
	light_pillar.scale = Vector3(0.07, direction.length(), 0.07)


func _projected_distance(a: Node3D, b: Node3D) -> float:
	return camera.unproject_position(a.global_position).distance_to(
		camera.unproject_position(b.global_position)
	)


func _pointer_near_moon(screen_position: Vector2, radius: float) -> bool:
	return screen_position.distance_to(camera.unproject_position(moon.global_position)) <= radius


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
	if phase == Phase.THREE_WINDOWS and beam_ready:
		var pulse := 1.0 + sin(_elapsed * 6.0) * 0.08
		gate_rune.scale = Vector3.ONE * pulse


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


func _update_moon_facing() -> void:
	var screen_right := camera.global_transform.basis.x.normalized()
	var toward_camera := (camera.global_position - moon_facing.global_position).normalized()
	var screen_forward := screen_right.cross(toward_camera).normalized()
	moon_facing.global_basis = Basis(screen_right, toward_camera, screen_forward).orthonormalized()


func _show_hint() -> void:
	if phase == Phase.INTRO or phase == Phase.FINISHED:
		return
	_hints_given += 1
	if phase == Phase.RETURN_BRIDGE:
		if bridge_distance < 120.0:
			hud.show_toast("已经很近了。留意两枚金色火花，而不是桥本身。")
		else:
			hud.show_toast("把匣子的侧面慢慢翻过来；断口应该会在某个斜角重叠。")
	elif phase == Phase.THREE_WINDOWS:
		if beam_distance < 100.0:
			hud.show_toast("很近了。月亮不是目标，它只是光路中间的孔。")
		else:
			hud.show_toast("先把月亮拖到三扇窗之间，再同时转动匣子。")


func _apply_static_glow() -> void:
	bridge_spark_a.set_meta("base_scale", bridge_spark_a.scale)
	bridge_spark_b.set_meta("base_scale", bridge_spark_b.scale)
	bridge_guide_spark_a.set_meta("base_scale", bridge_guide_spark_a.scale)
	bridge_guide_spark_b.set_meta("base_scale", bridge_guide_spark_b.scale)
	beam_guide_mark.set_meta("base_scale", beam_guide_mark.scale)
	moon_guide_spark.set_meta("base_scale", moon_guide_spark.scale)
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
		"BottomWorld": 6,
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
		[Vector3(0, -2.015, 0), Vector3(90, 0, 0), 6],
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
	_apply_stencil_to_group(moon_arm, 5)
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
