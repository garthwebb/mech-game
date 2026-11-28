class_name ObstacleData
extends Resource

## World obstacle: rock, cliff, tree, building... Obstacles are always
## single-part (no multi-hitbox/armor complexity like mechs) so destructible
## ones just carry a flat health pool. Indestructible ones are permanent
## collision + visual and never call take_damage's destroy path.

@export_group("Identity")
@export var id: StringName
@export var display_name: String

@export_group("Body")
@export var destructible := false
@export var max_health := 30.0
@export var collision_shape: Shape2D

@export_group("Presentation")
@export var intact_points: PackedVector2Array
@export var intact_color := Color(0.5, 0.5, 0.5)
## Empty = destruction removes the obstacle entirely (e.g. a shattered
## crate); non-empty = it becomes rubble/a stump that no longer blocks
## movement, line of sight, or shots.
@export var destroyed_points: PackedVector2Array = PackedVector2Array()
@export var destroyed_color := Color(0.35, 0.3, 0.25)
@export var sfx_hit: StringName
@export var sfx_destroyed: StringName

@export_group("Loot")
@export var drops: Array[DropData] = []
