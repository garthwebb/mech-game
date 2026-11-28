class_name EnemyData
extends Resource

## One enemy type (mech, quadruped, tank, fixed turret...). Deliberately not
## a MechData subclass: enemies bake in their weapons/armor instead of doing
## loadout, but they share the same WeaponData, ArmorData, and hit-location
## damage system as the player.

@export_group("Identity")
@export var id: StringName
@export var display_name: String
@export var icon: Texture2D

@export_group("Body")
## Scene providing this enemy's body/visuals; spawned by the mission.
@export var scene: PackedScene
@export var movement_type: Types.MovementType = Types.MovementType.BIPED
@export var move_speed := 160.0
@export var turn_speed := 3.0  ## radians per second

@export_group("Combat")
@export var hit_locations: Array[HitLocationData] = []
@export var weapons: Array[WeaponData] = []
@export var armor: Array[ArmorData] = []
@export var ai_profile: AIProfileData

@export_group("Loot")
@export var drops: Array[DropData] = []

@export_group("Presentation")
@export var sprite_frames: SpriteFrames
@export var sfx_destroyed: StringName
