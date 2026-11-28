class_name ArmorBehavior
extends RefCounted

## Base class for bespoke armor/defense logic (laser reflection, ablative
## depletion, chaff decoys, shield projectile-slowing...). Reference a
## subclass from ArmorData.behavior_script; one instance is created per
## equipped armor item.
##
## Behaviors run before the armor's damage_modifiers and point pool, in
## equip order, before the remaining damage reaches the struck hit location.


## Modify incoming damage. Return the packet to pass along, or null to
## consume the hit entirely (reflected, decoyed...).
func modify_damage(packet: DamagePacket, _armor_data: ArmorData, _wearer: Node2D) -> DamagePacket:
	return packet


## Called after a hit resolves against the wearer (for reactions/VFX).
func on_hit(_armor_data: ArmorData, _wearer: Node2D) -> void:
	pass
