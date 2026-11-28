class_name WeaponData
extends Resource

## Data definition for one weapon (or utility item: smoke, EMP, mines —
## utilities are weapons with a behavior script). Adding a weapon means
## creating a new .tres from this class, not touching combat code.

@export_group("Identity")
@export var id: StringName
@export var display_name: String
@export_multiline var description: String
@export var icon: Texture2D

@export_group("Loadout")
@export var weight := 5.0
@export var bulk: Types.Bulk = Types.Bulk.COMPACT

@export_group("Resource Use")
@export var resource_type: Types.WeaponResource = Types.WeaponResource.AMMO
## ENERGY only: power drawn from the mech core per shot.
@export var energy_per_shot := 0.0
## AMMO only: starting/maximum ammo pool for the mission.
@export var max_ammo := 0
@export var ammo_per_shot := 1

@export_group("Firing")
@export var fire_rate := 5.0  ## shots per second
@export var fire_range := 500.0
@export var spread_degrees := 0.0
@export var damage := 5.0
@export var damage_type: Types.DamageType = Types.DamageType.KINETIC
## 0 = single-target hit.
@export var aoe_radius := 0.0

@export_group("Delivery")
@export var projectile_scene: PackedScene
## 0 = hitscan (instant beam).
@export var projectile_speed := 800.0

@export_group("Hooks")
## Optional script extending WeaponBehavior for bespoke logic
## (homing, arcing, mine arming, smoke clouds...).
@export var behavior_script: Script
@export var sprite_frames: SpriteFrames
@export var sfx_fire: StringName
@export var sfx_impact: StringName
@export var sfx_empty: StringName
