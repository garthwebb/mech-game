class_name PickupData
extends Resource

## A collectible found in missions: scavenged ammo, salvaged parts, alien
## tech... What it actually does lives in its behavior script, so new pickup
## types are new resources + behaviors, not engine changes.

@export var id: StringName
@export var display_name: String
@export var icon: Texture2D
@export var sprite_frames: SpriteFrames
## Script extending PickupBehavior; applied on collection.
@export var behavior_script: Script
## Free-form config read by the behavior (e.g. {"weapon_id": "lmg", "ammo": 50}).
@export var params: Dictionary = {}
@export var sfx_pickup: StringName
