class_name MountPointData
extends Resource

## A hardpoint on a chassis where a weapon or armor item can be installed.
## Bulk is ordered: a BULKY mount takes anything, a COMPACT mount only
## compact items. Chassis define 1..N of these.

@export var id: StringName
@export var display_name: String
@export var max_bulk: Types.Bulk = Types.Bulk.STANDARD
## Position of the mounted item relative to the actor's origin (facing +X).
@export var offset := Vector2.ZERO


func accepts(bulk: Types.Bulk) -> bool:
	return bulk <= max_bulk
