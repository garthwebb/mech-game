class_name MechData
extends Resource

## A player mech chassis: power plant, mobility, carry capacity, hardpoints,
## and the part-based damage model.

@export_group("Identity")
@export var id: StringName
@export var display_name: String
@export_multiline var description: String
@export var icon: Texture2D

@export_group("Power")
@export var power_capacity := 100.0
@export var power_regen := 10.0  ## per second
## When power falls below this fraction of capacity the core browns out:
## energy weapons lock until it recovers above the threshold.
@export var brownout_threshold := 0.15

@export_group("Mobility")
@export var move_speed := 220.0
## Torso/aim rotation rate, radians per second.
@export var turn_speed := 4.0
## Legs rotation rate, radians per second — sets the turning radius. Like
## acceleration, it is scaled down by total weight at runtime.
@export var legs_turn_speed := 3.5
## Dry mass of the chassis itself; equipped weapon/armor weight adds to it.
@export var base_weight := 40.0
## px/s^2 when unladen. Effective acceleration scales with
## base_weight / total_weight, so heavy loadouts feel sluggish.
@export var acceleration := 900.0
## Braking (and slowing to a lower speed) is this much stronger than
## accelerating. Legs dig in harder than they push off.
@export var brake_multiplier := 1.5

@export_group("Capacity")
## Total weight of equipped weapons + armor may not exceed this.
@export var carry_capacity := 50.0
@export var weapon_mounts: Array[MountPointData] = []
@export var armor_mounts: Array[MountPointData] = []

@export_group("Damage Model")
@export var hit_locations: Array[HitLocationData] = []

@export_group("Presentation")
@export var sprite_frames: SpriteFrames
@export var sfx_footstep: StringName
