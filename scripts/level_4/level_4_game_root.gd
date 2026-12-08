extends "res://scripts/game/game_root.gd"

@export var popup_manager_path: NodePath

@onready var popup_manager: Node = get_node(popup_manager_path)
var _current_world_room: Node


func _ready() -> void:
	super._ready()
	popup_manager.trap_cleared.connect(_on_popup_trap_cleared)
	_connect_current_room()


func _connect_current_room() -> void:
	_current_world_room = room_manager.current_room
	if _current_world_room != null and _current_world_room.has_signal("popup_trap_started"):
		_current_world_room.popup_trap_started.connect(_on_popup_trap_started)


func _on_popup_trap_started() -> void:
	popup_manager.start_trap()


func _on_popup_trap_cleared() -> void:
	if _current_world_room != null and is_instance_valid(_current_world_room):
		_current_world_room.enable_door()
