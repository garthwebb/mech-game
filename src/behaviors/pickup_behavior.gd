@tool
class_name PickupBehavior
extends RefCounted

## Base class for pickup effects (ammo scavenge, salvage, alien tech...).
## Reference a subclass from PickupData.behavior_script. Reads its config
## from PickupData.params.


## Return true if the pickup was consumed (false = collector can't use it,
## e.g. ammo for a weapon they don't carry — leave it on the ground).
func on_collected(_pickup_data: PickupData, _collector: Node2D) -> bool:
	return true


## Editor-side check: report anything wrong with this pickup's params (the
## content_forge validator calls this). Override in behaviors that require
## specific params, so validation knowledge lives with the behavior instead
## of being hardcoded into the validator.
func validate_params(_params: Dictionary) -> PackedStringArray:
	return PackedStringArray()
