extends Node

## Autoload: ContentDB. Loads every content resource at startup so screens
## can enumerate content without hardcoded paths — dropping a new .tres into
## the right folder makes it appear everywhere. Categories and folders come
## from ContentCatalog, so this file needs no change when one is added.

var chassis: Array[MechData] = []
var weapons: Array[WeaponData] = []
var armor: Array[ArmorData] = []
var enemies: Array[EnemyData] = []
var pickups: Array[PickupData] = []
var obstacles: Array[ObstacleData] = []


func _ready() -> void:
	reload()


func reload() -> void:
	# Type-filtered rather than assigned wholesale: a stray resource of the
	# wrong type in a content folder should be skipped (content_forge's
	# validator reports it), not crash startup.
	chassis.clear()
	weapons.clear()
	armor.clear()
	enemies.clear()
	pickups.clear()
	obstacles.clear()
	for res in ContentCatalog.scan(&"chassis"):
		if res is MechData:
			chassis.append(res)
	for res in ContentCatalog.scan(&"weapons"):
		if res is WeaponData:
			weapons.append(res)
	for res in ContentCatalog.scan(&"armor"):
		if res is ArmorData:
			armor.append(res)
	for res in ContentCatalog.scan(&"enemies"):
		if res is EnemyData:
			enemies.append(res)
	for res in ContentCatalog.scan(&"pickups"):
		if res is PickupData:
			pickups.append(res)
	for res in ContentCatalog.scan(&"obstacles"):
		if res is ObstacleData:
			obstacles.append(res)
