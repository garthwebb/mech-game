class_name PickupSpawner
extends Object

## Shared helper: roll a DropData list and spawn the resulting pickups at a
## world position. Used by defeated enemies and destroyed obstacles alike.

const PICKUP_SCENE := preload("res://scenes/world/pickup.tscn")


static func spawn_drops(drops: Array[DropData], at: Vector2, parent: Node) -> void:
	for drop in drops:
		if randf() > drop.chance:
			continue
		var count := randi_range(drop.min_count, drop.max_count)
		for i in count:
			var pickup: Pickup = PICKUP_SCENE.instantiate()
			# Position before add_child: see the mission spawning rule.
			pickup.position = at + Vector2(randf_range(-16.0, 16.0), randf_range(-16.0, 16.0))
			parent.add_child(pickup)
			pickup.setup(drop.pickup)
