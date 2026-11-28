class_name WeaponBehavior
extends RefCounted

## Base class for bespoke weapon logic (homing, arcing, mine arming, smoke
## clouds, EMP bursts...). Reference a subclass from WeaponData.behavior_script;
## one instance is created per equipped weapon. Override only what you need.
##
## NOTE: hook signatures will firm up when the combat milestone lands a typed
## DamagePacket/context — treat this as the stable set of extension points.


## Called when the weapon attempts to fire. Return false to suppress the
## default projectile spawn (fully custom fire logic).
func on_fire(_weapon_data: WeaponData, _shooter: Node2D) -> bool:
	return true


## Called every physics frame for each live projectile of this weapon.
func on_projectile_update(_projectile: Node2D, _delta: float) -> void:
	pass


## Called when a projectile of this weapon hits something.
func on_impact(_projectile: Node2D, _target: Node) -> void:
	pass
