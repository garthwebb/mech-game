class_name EnemySpawn
extends Marker2D

## Place in a map scene and assign an EnemyData; the mission spawns that
## enemy here at start (facing the marker's rotation).

@export var data: EnemyData


func _ready() -> void:
	add_to_group(&"enemy_spawns")
