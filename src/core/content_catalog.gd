@tool
class_name ContentCatalog
extends RefCounted

## Single source of truth for what content types exist, where their .tres
## files live, and how to create a new one. Both the runtime ContentDB and
## the content_forge editor plugin read from here, so adding a whole new
## content category is a one-entry change in this file.
##
## Deliberately lives in src/ rather than addons/: runtime code must never
## depend on an editor plugin being present.

const CATEGORIES: Array[Dictionary] = [
	{"id": &"chassis", "label": "Chassis", "folder": "res://content/chassis"},
	{"id": &"weapons", "label": "Weapons", "folder": "res://content/weapons"},
	{"id": &"armor", "label": "Armor", "folder": "res://content/armor"},
	{"id": &"enemies", "label": "Enemies", "folder": "res://content/enemies"},
	{"id": &"pickups", "label": "Pickups", "folder": "res://content/pickups"},
	{"id": &"obstacles", "label": "Obstacles", "folder": "res://content/obstacles"},
]


static func category(category_id: StringName) -> Dictionary:
	for entry in CATEGORIES:
		if entry.id == category_id:
			return entry
	return {}


static func folder_for(category_id: StringName) -> String:
	return category(category_id).get("folder", "")


## All resources in one category, sorted by display name.
static func scan(category_id: StringName) -> Array[Resource]:
	var found: Array[Resource] = []
	var path := folder_for(category_id)
	if path.is_empty():
		return found
	var dir := DirAccess.open(path)
	if dir == null:
		return found
	for file in dir.get_files():
		# In exported builds resources appear as <name>.tres.remap.
		var resource_file := file.trim_suffix(".remap")
		if resource_file.ends_with(".tres") or resource_file.ends_with(".res"):
			var res := ResourceLoader.load(path.path_join(resource_file)) as Resource
			if res != null:
				found.append(res)
	found.sort_custom(func(a: Resource, b: Resource) -> bool:
		return String(a.get("display_name")) < String(b.get("display_name")))
	return found


## A new resource for this category, pre-filled so it is immediately valid
## rather than a blank that fails validation. Returns null for unknown ids.
static func make_template(category_id: StringName, item_name: String) -> Resource:
	var id := to_id(item_name)
	match category_id:
		&"chassis":
			return _template_chassis(id, item_name)
		&"weapons":
			var weapon := WeaponData.new()
			weapon.id = id
			weapon.display_name = item_name
			weapon.max_ammo = 100
			return weapon
		&"armor":
			var armor := ArmorData.new()
			armor.id = id
			armor.display_name = item_name
			return armor
		&"enemies":
			return _template_enemy(id, item_name)
		&"pickups":
			return _template_pickup(id, item_name)
		&"obstacles":
			var obstacle := ObstacleData.new()
			obstacle.id = id
			obstacle.display_name = item_name
			obstacle.collision_shape = RectangleShape2D.new()
			obstacle.intact_points = PackedVector2Array([
				Vector2(-20, -20), Vector2(20, -20), Vector2(20, 20), Vector2(-20, 20)])
			return obstacle
	return null


## "VG-2 Sentinel!" -> "vg_2_sentinel"
static func to_id(item_name: String) -> StringName:
	var out := ""
	var last_was_sep := true
	for character in item_name.to_lower():
		if character.is_valid_identifier() or character.is_valid_int():
			out += character
			last_was_sep = false
		elif not last_was_sep:
			out += "_"
			last_was_sep = true
	return StringName(out.trim_suffix("_"))


## Defaults to an ammo pickup — the common case, and the only concrete
## behavior so far. Points at an existing ammo weapon so the new resource is
## valid on creation; swap the behavior_script in the Inspector for others.
static func _template_pickup(id: StringName, item_name: String) -> PickupData:
	var pickup := PickupData.new()
	pickup.id = id
	pickup.display_name = item_name
	pickup.behavior_script = load("res://src/behaviors/pickup/ammo_pickup_behavior.gd")
	var weapon_id := &""
	for weapon in scan(&"weapons"):
		if weapon is WeaponData and weapon.resource_type == Types.WeaponResource.AMMO:
			weapon_id = weapon.id
			break
	pickup.params = {"weapon_id": weapon_id, "amount": 25}
	return pickup


static func _template_chassis(id: StringName, item_name: String) -> MechData:
	var chassis := MechData.new()
	chassis.id = id
	chassis.display_name = item_name

	var mount := MountPointData.new()
	mount.id = &"main_mount"
	mount.display_name = "Main Mount"
	mount.max_bulk = Types.Bulk.STANDARD
	mount.offset = Vector2(10, 0)
	chassis.weapon_mounts = [mount] as Array[MountPointData]

	var armor_mount := MountPointData.new()
	armor_mount.id = &"hull"
	armor_mount.display_name = "Hull Plating"
	armor_mount.max_bulk = Types.Bulk.STANDARD
	chassis.armor_mounts = [armor_mount] as Array[MountPointData]

	# Every actor needs a DESTROY_ACTOR part or it can never die.
	var core := HitLocationData.new()
	core.id = &"core"
	core.display_name = "Reactor Core"
	core.max_health = 40.0
	core.attachment = Types.Attachment.TURRET
	core.on_destroyed = Types.DestroyEffect.DESTROY_ACTOR
	var core_shape := RectangleShape2D.new()
	core_shape.size = Vector2(18, 18)
	core.hitbox_shape = core_shape
	chassis.hit_locations = [core] as Array[HitLocationData]
	return chassis


static func _template_enemy(id: StringName, item_name: String) -> EnemyData:
	var enemy := EnemyData.new()
	enemy.id = id
	enemy.display_name = item_name

	var core := HitLocationData.new()
	core.id = &"core"
	core.display_name = "Core"
	core.max_health = 35.0
	core.attachment = Types.Attachment.TURRET
	core.on_destroyed = Types.DestroyEffect.DESTROY_ACTOR
	var core_shape := RectangleShape2D.new()
	core_shape.size = Vector2(20, 18)
	core.hitbox_shape = core_shape
	enemy.hit_locations = [core] as Array[HitLocationData]

	enemy.ai_profile = AIProfileData.new()
	return enemy
