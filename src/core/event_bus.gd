extends Node

## Global signal hub (autoload: EventBus). Combat, HUD, audio, and mission
## logic communicate through these instead of direct references.

signal part_damaged(actor: Node2D, part_id: StringName, health: float, max_health: float)
signal part_destroyed(actor: Node2D, part_id: StringName)
signal actor_destroyed(actor: Node2D)
signal pickup_collected(collector: Node2D, pickup: PickupData)
signal mission_completed
signal mission_failed
