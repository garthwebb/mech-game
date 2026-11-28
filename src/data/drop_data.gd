class_name DropData
extends Resource

## One entry in an enemy's loot table (ammo scavenge, salvage, tech...).

@export var pickup: PickupData
@export_range(0.0, 1.0) var chance := 1.0
@export var min_count := 1
@export var max_count := 1
