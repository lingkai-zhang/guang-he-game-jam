class_name Door
extends Node3D

# 修复②: 门是实体 slab。关 = 升起挡路(红色发光 + 方向徽标);
# 开 = Tween 下沉到地面以下(绿色 + 徽标变 ✓)。门框 arch 常驻。
@export var req: int = 0
var is_open := false
@onready var slab: MeshInstance3D = $Slab
@onready var badge: Label3D = $Badge

const CLOSED_Y := 0.75      # slab 中心(升起, 挡路)
const OPEN_Y := -1.05       # slab 中心(下沉到地面以下, 让路)

func setup(r: int, open: bool) -> void:
	req = r
	is_open = open
	_apply(false)

func set_open(o: bool, animate: bool = true) -> void:
	is_open = o
	_apply(animate)

func _apply(animate: bool) -> void:
	var target_y := OPEN_Y if is_open else CLOSED_Y
	var col := MazeData.COL_DOOR_OPEN if is_open else MazeData.COL_DOOR_CLOSED
	if animate and slab:
		var tw := create_tween()
		tw.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(slab, "position:y", target_y, 0.34)
	elif slab:
		slab.position.y = target_y
	if slab:
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(col.r, col.g, col.b, 0.94)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = 0.5 if is_open else 1.0
		m.roughness = 0.4
		slab.material_override = m
	if badge:
		var f: Dictionary = MazeData.FACING[req]
		badge.text = ("✓ " + String(f["l"])) if is_open else (String(f["a"]) + " " + String(f["l"]))
		badge.modulate = Color(0.55, 1.0, 0.72) if is_open else Color(1.0, 0.72, 0.68)
