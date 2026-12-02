class_name Player
extends Node3D

# 玩家 (player.tscn)。父节点是 Spin, 随地图朝向一起旋转; 翻面时不翻滚(保持直立)。
var size := Vector2i(7, 7)
var cell := Vector2i.ZERO
var _t := 0.0
@onready var visual: Node3D = $Visual

func configure(sz: Vector2i) -> void:
	size = sz

func set_cell(c: Vector2i) -> void:
	cell = c
	position = MazeData.grid_to_local(c, size)

func step_to(c: Vector2i, time: float = MazeData.STEP_TIME) -> Signal:
	cell = c
	var target := MazeData.grid_to_local(c, size)
	var tw := create_tween()
	tw.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "position", target, time)
	return tw.finished

func _process(delta: float) -> void:
	_t += delta
	if visual:
		visual.position.y = sin(_t * 2.4) * 0.05
