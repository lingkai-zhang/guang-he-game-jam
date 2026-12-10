extends Node2D

signal narrative_event(event_id: String)

const PLATFORM_WIDTH := 112.0
const PLATFORM_HEIGHT := 22.0
const PLATFORM_GAP := 72.0
const SCROLL_SPEED := 76.0
const SPAWN_X := 960.0
const LANES: Array[float] = [340.0, 290.0, 250.0, 310.0]

@export var room_index: int = 3

@onready var fall_hazard: Area2D = $FallHazard
@onready var movers: Node2D = $Movers
@onready var player: CharacterBody2D = get_tree().get_first_node_in_group("player") as CharacterBody2D

var _metal: Texture2D = preload("res://pixels/env/floor_metal.png")
var _spawn_wait := 0.0
var _lane_index := 0


func _ready() -> void:
	fall_hazard.monitoring = false
	fall_hazard.body_entered.connect(_on_fall_body_entered)
	_seed_platforms()


func _physics_process(delta: float) -> void:
	if player != null and not player.is_dead:
		if player.position.y > 510.0 or player.position.x < -30.0:
			player.die(&"boundary")
	_scroll_platforms(delta)


func arm_triggers() -> void:
	fall_hazard.monitoring = true


func get_entry_position(_entry_side: int) -> Vector2:
	return Vector2(80.0, 430.0)


func _seed_platforms() -> void:
	var x := SPAWN_X
	var lane := 0
	while x > -PLATFORM_WIDTH:
		_add_platform(LANES[lane], x)
		x -= PLATFORM_WIDTH + PLATFORM_GAP
		lane = (lane + 1) % LANES.size()
	_lane_index = lane
	_spawn_wait = (PLATFORM_WIDTH + PLATFORM_GAP) / SCROLL_SPEED


func _scroll_platforms(delta: float) -> void:
	_spawn_wait -= delta
	if _spawn_wait <= 0.0:
		_add_platform(LANES[_lane_index], SPAWN_X)
		_lane_index = (_lane_index + 1) % LANES.size()
		_spawn_wait += (PLATFORM_WIDTH + PLATFORM_GAP) / SCROLL_SPEED
	for platform in movers.get_children():
		var body := platform as AnimatableBody2D
		if body == null:
			continue
		body.position.x -= SCROLL_SPEED * delta
		if body.position.x + PLATFORM_WIDTH < 0.0:
			body.queue_free()


func _add_platform(surface_y: float, left_x: float) -> void:
	var body := AnimatableBody2D.new()
	body.sync_to_physics = true
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = Vector2(left_x, surface_y)
	var shape := RectangleShape2D.new()
	shape.size = Vector2(PLATFORM_WIDTH, PLATFORM_HEIGHT)
	var collision := CollisionShape2D.new()
	collision.position = Vector2(PLATFORM_WIDTH * 0.5, PLATFORM_HEIGHT * 0.5)
	collision.shape = shape
	body.add_child(collision)
	var art := Sprite2D.new()
	art.texture = _metal
	art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	art.centered = false
	art.z_index = -1
	art.position = Vector2(0.0, -2.0)
	art.region_enabled = true
	art.region_rect = Rect2(0.0, 0.0, PLATFORM_WIDTH, 24.0)
	body.add_child(art)
	movers.add_child(body)


func _on_fall_body_entered(body: Node) -> void:
	if body.is_in_group("player") and body.has_method("die"):
		body.die(&"boundary")
