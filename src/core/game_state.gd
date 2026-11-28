extends Node

## Autoload: GameState. Carries the player's choices between screens
## (loadout -> mission) and, later, campaign progress.

var chassis: MechData

## MountPointData.id (StringName) -> WeaponData / ArmorData.
var weapon_loadout: Dictionary = {}
var armor_loadout: Dictionary = {}

## Set by MissionController when a mission ends; read by the debrief screen.
var last_mission_won := false
var last_mission_duration := 0.0
var last_enemies_destroyed := 0
var last_enemies_total := 0


func reset_loadout() -> void:
	chassis = null
	weapon_loadout.clear()
	armor_loadout.clear()


func loadout_weight() -> float:
	var total := 0.0
	for weapon: WeaponData in weapon_loadout.values():
		total += weapon.weight
	for armor: ArmorData in armor_loadout.values():
		total += armor.weight
	return total
