@tool
class_name AmmoPickupBehavior
extends PickupBehavior

## Refills ammo on a matching equipped weapon mount, up to that weapon's
## max_ammo. Params: {"weapon_id": StringName, "amount": int}. If the
## collector isn't carrying that weapon, the pickup is left on the ground.


func validate_params(params: Dictionary) -> PackedStringArray:
	var problems := PackedStringArray()
	var weapon_id := StringName(params.get("weapon_id", &""))
	if weapon_id.is_empty():
		problems.append("params.weapon_id is missing — pickup can never match a weapon")
	elif not ContentCatalog.scan(&"weapons").any(
			func(w: WeaponData) -> bool: return w.id == weapon_id):
		problems.append("params.weapon_id '%s' matches no weapon in content/weapons" % weapon_id)
	if int(params.get("amount", 0)) <= 0:
		problems.append("params.amount must be > 0")
	return problems


func on_collected(pickup_data: PickupData, collector: Node2D) -> bool:
	var weapon_id: StringName = pickup_data.params.get("weapon_id", &"")
	var amount: int = pickup_data.params.get("amount", 0)
	for mount: WeaponMount in collector.mounts:
		if mount.weapon.id == weapon_id and mount.weapon.resource_type == Types.WeaponResource.AMMO:
			mount.ammo = mini(mount.ammo + amount, mount.weapon.max_ammo)
			return true
	return false
