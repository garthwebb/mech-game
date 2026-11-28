class_name Obstacle
extends StaticBody2D

## Data-driven world obstacle. Lives on the "world" physics layer like any
## wall, so it blocks movement, AI line-of-sight, and stops shots for free —
## no separate hitbox layer needed. Destructible obstacles are a flat health
## pool (see ObstacleData); indestructible ones just never take damage.

signal destroyed

@export var data: ObstacleData

var health := 0.0
var dead := false

var _visual: Polygon2D
var _shape: CollisionShape2D


func _ready() -> void:
	collision_layer = 1  # world
	_shape = CollisionShape2D.new()
	_shape.shape = data.collision_shape
	add_child(_shape)
	_visual = Polygon2D.new()
	_visual.polygon = data.intact_points
	_visual.color = data.intact_color
	add_child(_visual)
	if data.destructible:
		health = data.max_health


func take_damage(packet: DamagePacket) -> void:
	if not data.destructible or dead:
		return
	health -= packet.amount
	AudioManager.play(data.sfx_hit, global_position)
	if health <= 0.0:
		_destroy()


func _destroy() -> void:
	dead = true
	AudioManager.play(data.sfx_destroyed, global_position)
	CombatFX.debris_burst(get_tree().current_scene, global_position, 26.0)
	PickupSpawner.spawn_drops(data.drops, global_position, get_tree().current_scene)
	destroyed.emit()
	if data.destroyed_points.is_empty():
		queue_free()
	else:
		_visual.polygon = data.destroyed_points
		_visual.color = data.destroyed_color
		_shape.set_deferred(&"disabled", true)
