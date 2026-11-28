class_name Pickup
extends Area2D

## A collectible dropped by defeated enemies or destroyed obstacles.
## PickupSpawner instantiates and calls setup() — nothing places these
## directly in a map scene, since they only make sense as drops.

const PICKUPS_LAYER := 1 << 4  # physics layer 5: pickups
const PLAYER_LAYER := 1 << 1  # physics layer 2: player

var data: PickupData

var _behavior: PickupBehavior
var _base_y := 0.0
var _bob_phase := randf() * TAU


func setup(p_data: PickupData) -> void:
	add_to_group(&"pickups")
	data = p_data
	if data.behavior_script != null:
		_behavior = data.behavior_script.new()
	collision_layer = PICKUPS_LAYER
	collision_mask = PLAYER_LAYER
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 14.0
	shape.shape = circle
	add_child(shape)
	var visual := Polygon2D.new()
	visual.polygon = PackedVector2Array([
		Vector2(0, -11), Vector2(9, 0), Vector2(0, 11), Vector2(-9, 0)])
	visual.color = Color(0.95, 0.78, 0.25)
	add_child(visual)
	_base_y = position.y
	body_entered.connect(_on_body_entered)


func _process(delta: float) -> void:
	_bob_phase += delta * 2.5
	position.y = _base_y + sin(_bob_phase) * 3.0


func _on_body_entered(body: Node2D) -> void:
	if _behavior != null and not _behavior.on_collected(data, body):
		return  # collector can't use this yet; leave it on the ground
	AudioManager.play(data.sfx_pickup, global_position)
	EventBus.pickup_collected.emit(body, data)
	queue_free()
