class_name DamagePacket
extends RefCounted

## One hit traveling through the damage pipeline. Armor behaviors may modify
## it (or return null from modify_damage to consume it entirely) before the
## remainder is applied to the struck hit location.

var amount := 0.0
var damage_type: Types.DamageType = Types.DamageType.KINETIC
var source: Node2D
var position := Vector2.ZERO
var direction := Vector2.ZERO
## LASER hits can be bounced by reflective armor.
var reflectable := false


static func from_weapon(weapon: WeaponData, shooter: Node2D, at: Vector2, dir: Vector2) -> DamagePacket:
	var packet := DamagePacket.new()
	packet.amount = weapon.damage
	packet.damage_type = weapon.damage_type
	packet.source = shooter
	packet.position = at
	packet.direction = dir
	packet.reflectable = weapon.damage_type == Types.DamageType.LASER
	return packet
