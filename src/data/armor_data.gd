class_name ArmorData
extends Resource

## Data definition for one armor/defense item. Straightforward resistances
## live in damage_modifiers; anything with real logic (reflection, ablative
## depletion, chaff decoys) goes in a behavior script.

@export_group("Identity")
@export var id: StringName
@export var display_name: String
@export_multiline var description: String
@export var icon: Texture2D

@export_group("Loadout")
@export var weight := 5.0
@export var bulk: Types.Bulk = Types.Bulk.COMPACT

@export_group("Protection")
@export var armor_points := 25.0
## Types.DamageType (int) -> float multiplier on incoming damage of that
## type. Missing keys default to 1.0 (no effect).
@export var damage_modifiers: Dictionary = {}

@export_group("Hooks")
## Optional script extending ArmorBehavior.
@export var behavior_script: Script
@export var sfx_hit: StringName


func modifier_for(damage_type: Types.DamageType) -> float:
	return damage_modifiers.get(damage_type, 1.0)
