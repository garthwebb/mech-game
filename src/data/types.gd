class_name Types
extends RefCounted

## Shared enums for all content resources. Values are serialized into .tres
## files as ints, so append new entries at the end — never reorder.

## Ordered by size: a mount accepts items of its max bulk or smaller.
enum Bulk { COMPACT, STANDARD, BULKY }


static func bulk_name(bulk: Bulk) -> String:
	return ["Compact", "Standard", "Bulky"][bulk]

enum DamageType { KINETIC, EXPLOSIVE, LASER, PARTICLE, EMP }

enum WeaponResource { AMMO, ENERGY }

enum MovementType { BIPED, QUADRUPED, TRACKED, STATIONARY }

## What happens to the owning actor when a hit location is destroyed.
enum DestroyEffect { NONE, SLOW, IMMOBILIZE, DISABLE_WEAPON_MOUNT, DESTROY_ACTOR }

## Which frame of a two-frame actor a hit location rides on: CHASSIS moves
## with the legs/hull, TURRET with the independently rotating torso/turret.
enum Attachment { CHASSIS, TURRET }

enum PatrolStyle { NONE, LOITER, WAYPOINTS }
