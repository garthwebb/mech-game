@tool
class_name ContentValidator
extends RefCounted

## Checks every content resource (and map scene) for the mistakes that are
## easy to make in the Inspector and only show up as a broken mission later:
## a mech with no way to die, a hit location wired to a mount that doesn't
## exist, an ammo weapon with an empty pool, a map spawn with no EnemyData.
##
## Deliberately UI-free so it can run headlessly as well as from the dock.
## Each issue is {severity: "error"|"warning", source: String, message: String}.

const MAPS_FOLDER := "res://scenes/maps"
const SOUND_LIBRARY_PATH := "res://content/audio/sound_library.tres"

## Sound ids played from code rather than named in a content resource, so
## the reference scan below cannot find them. Keep in sync with the
## AudioManager.play(&"...") call sites.
const CODE_REFERENCED_SOUNDS: Array[StringName] = [&"part_destroyed", &"mech_destroyed"]


func validate_all() -> Array[Dictionary]:
	var issues: Array[Dictionary] = []
	for entry in ContentCatalog.CATEGORIES:
		issues.append_array(validate_category(entry.id))
	issues.append_array(validate_maps())
	issues.append_array(validate_audio())
	return issues


## Unresolved sound ids are the one content mistake that fails completely
## silently at runtime (AudioManager ignores unknown ids by design, so that
## content can name a sound before the audio exists) — which is exactly why
## it is worth reporting here.
func validate_audio() -> Array[Dictionary]:
	var issues: Array[Dictionary] = []
	var library := ResourceLoader.load(SOUND_LIBRARY_PATH) as SoundLibraryData
	if library == null:
		issues.append(_warning(SOUND_LIBRARY_PATH.get_file(),
			"no sound library — every sound in the game will be silent"))
		return issues

	var index := library.build_index()
	for i in library.entries.size():
		var entry := library.entries[i]
		if entry == null:
			issues.append(_error(SOUND_LIBRARY_PATH.get_file(), "entries[%d] is empty" % i))
		elif entry.id.is_empty():
			issues.append(_error(SOUND_LIBRARY_PATH.get_file(), "entries[%d] has no id" % i))
		elif entry.stream == null:
			issues.append(_error(SOUND_LIBRARY_PATH.get_file(),
				"'%s' has no stream — it will be silent" % entry.id))
		elif entry.pitch_min > entry.pitch_max:
			issues.append(_error(SOUND_LIBRARY_PATH.get_file(),
				"'%s' has pitch_min above pitch_max" % entry.id))

	for missing in CODE_REFERENCED_SOUNDS:
		if not index.has(missing):
			issues.append(_warning(SOUND_LIBRARY_PATH.get_file(),
				"'%s' is played from code but missing from the library" % missing))

	# Any sfx_* field on any content resource must resolve.
	for category in ContentCatalog.CATEGORIES:
		for res in ContentCatalog.scan(category.id):
			for property in res.get_property_list():
				if not String(property.name).begins_with("sfx_"):
					continue
				var sound_id := StringName(res.get(property.name))
				if not sound_id.is_empty() and not index.has(sound_id):
					issues.append(_warning(res.resource_path.get_file(),
						"%s = '%s' is not in the sound library — it will be silent" % [
							property.name, sound_id]))
	return issues


func validate_category(category_id: StringName) -> Array[Dictionary]:
	var issues: Array[Dictionary] = []
	var seen_ids := {}
	for res in ContentCatalog.scan(category_id):
		var source := res.resource_path.get_file()
		issues.append_array(_validate_common(res, source, seen_ids))
		match category_id:
			&"chassis": issues.append_array(_validate_chassis(res, source))
			&"weapons": issues.append_array(_validate_weapon(res, source))
			&"armor": issues.append_array(_validate_armor(res, source))
			&"enemies": issues.append_array(_validate_enemy(res, source))
			&"pickups": issues.append_array(_validate_pickup(res, source))
			&"obstacles": issues.append_array(_validate_obstacle(res, source))
	return issues


func validate_maps() -> Array[Dictionary]:
	var issues: Array[Dictionary] = []
	var dir := DirAccess.open(MAPS_FOLDER)
	if dir == null:
		return issues
	for file in dir.get_files():
		var scene_file := file.trim_suffix(".remap")
		if not scene_file.ends_with(".tscn"):
			continue
		var packed := ResourceLoader.load(MAPS_FOLDER.path_join(scene_file)) as PackedScene
		if packed == null:
			issues.append(_error(scene_file, "failed to load map scene"))
			continue
		var root := packed.instantiate()
		var spawn_count := 0
		for node in _walk(root):
			if node is EnemySpawn:
				spawn_count += 1
				if node.data == null:
					issues.append(_error(scene_file,
						"EnemySpawn '%s' has no EnemyData assigned" % node.name))
			elif node is Obstacle and node.data == null:
				issues.append(_error(scene_file,
					"Obstacle '%s' has no ObstacleData assigned" % node.name))
		if spawn_count == 0:
			issues.append(_warning(scene_file,
				"no EnemySpawn markers — the destroy-all-enemies objective can never complete"))
		root.free()
	return issues


# --- per-type checks -------------------------------------------------------

func _validate_common(res: Resource, source: String, seen_ids: Dictionary) -> Array[Dictionary]:
	var issues: Array[Dictionary] = []
	var id := StringName(res.get("id"))
	if id.is_empty():
		issues.append(_error(source, "id is empty"))
	elif seen_ids.has(id):
		issues.append(_error(source, "duplicate id '%s' (also in %s)" % [id, seen_ids[id]]))
	else:
		seen_ids[id] = source
	if String(res.get("display_name")).strip_edges().is_empty():
		issues.append(_warning(source, "display_name is empty — shows as blank in menus"))
	return issues


func _validate_weapon(weapon: WeaponData, source: String) -> Array[Dictionary]:
	var issues: Array[Dictionary] = []
	if weapon.fire_rate <= 0.0:
		issues.append(_error(source, "fire_rate must be > 0 or the weapon never fires"))
	if weapon.fire_range <= 0.0:
		issues.append(_error(source, "fire_range must be > 0"))
	if weapon.resource_type == Types.WeaponResource.AMMO:
		if weapon.max_ammo <= 0:
			issues.append(_error(source, "ammo weapon has max_ammo 0 — it can never fire"))
		if weapon.ammo_per_shot <= 0:
			issues.append(_error(source, "ammo weapon has ammo_per_shot 0 — ammo is never consumed"))
	else:
		if weapon.energy_per_shot <= 0.0:
			issues.append(_warning(source, "energy weapon draws no power per shot"))
	if weapon.damage <= 0.0 and weapon.aoe_radius <= 0.0 and weapon.behavior_script == null:
		issues.append(_warning(source,
			"deals no damage and has no behavior_script — utility weapons need a behavior"))
	issues.append_array(_check_behavior(weapon.behavior_script, &"WeaponBehavior", source))
	return issues


func _validate_armor(armor: ArmorData, source: String) -> Array[Dictionary]:
	var issues: Array[Dictionary] = []
	if armor.armor_points < 0.0:
		issues.append(_error(source, "armor_points is negative"))
	var valid_types := Types.DamageType.values()
	for key in armor.damage_modifiers:
		if not (key is int) or not valid_types.has(key):
			issues.append(_error(source,
				"damage_modifiers key '%s' is not a Types.DamageType value" % str(key)))
		elif float(armor.damage_modifiers[key]) < 0.0:
			issues.append(_error(source, "damage_modifiers[%s] is negative" % str(key)))
	issues.append_array(_check_behavior(armor.behavior_script, &"ArmorBehavior", source))
	return issues


func _validate_chassis(chassis: MechData, source: String) -> Array[Dictionary]:
	var issues: Array[Dictionary] = []
	if chassis.weapon_mounts.is_empty():
		issues.append(_error(source, "no weapon_mounts — nothing can be equipped"))
	if chassis.carry_capacity <= 0.0:
		issues.append(_error(source, "carry_capacity must be > 0 or no loadout fits"))
	if chassis.base_weight <= 0.0:
		issues.append(_error(source, "base_weight must be > 0 (drives the momentum model)"))
	if chassis.move_speed <= 0.0:
		issues.append(_warning(source, "move_speed is 0 — the mech cannot move"))
	if chassis.power_capacity <= 0.0:
		issues.append(_error(source, "power_capacity must be > 0"))
	var mount_ids := _collect_ids(chassis.weapon_mounts, source, "weapon mount", issues)
	_collect_ids(chassis.armor_mounts, source, "armor mount", issues)
	issues.append_array(_validate_hit_locations(chassis.hit_locations, mount_ids, source))
	return issues


func _validate_enemy(enemy: EnemyData, source: String) -> Array[Dictionary]:
	var issues: Array[Dictionary] = []
	if enemy.ai_profile == null:
		issues.append(_warning(source, "no ai_profile — this enemy will never act"))
	if enemy.weapons.is_empty():
		issues.append(_warning(source, "no weapons — this enemy can never attack"))
	for i in enemy.weapons.size():
		if enemy.weapons[i] == null:
			issues.append(_error(source, "weapons[%d] is empty" % i))
	# EnemyBase auto-names its mounts enemy_mount_<i>, one per weapon.
	var mount_ids := {}
	for i in enemy.weapons.size():
		mount_ids[StringName("enemy_mount_%d" % i)] = true
	issues.append_array(_validate_hit_locations(enemy.hit_locations, mount_ids, source))
	if enemy.movement_type != Types.MovementType.STATIONARY and enemy.move_speed <= 0.0:
		issues.append(_warning(source, "mobile enemy has move_speed 0"))
	issues.append_array(_validate_drops(enemy.drops, source))
	return issues


func _validate_pickup(pickup: PickupData, source: String) -> Array[Dictionary]:
	var issues: Array[Dictionary] = []
	if pickup.behavior_script == null:
		issues.append(_error(source,
			"no behavior_script — collecting this pickup would have no effect"))
		return issues
	issues.append_array(_check_behavior(pickup.behavior_script, &"PickupBehavior", source))
	# Let the behavior validate its own params (see PickupBehavior).
	var behavior = pickup.behavior_script.new()
	if behavior is PickupBehavior:
		for problem in behavior.validate_params(pickup.params):
			issues.append(_error(source, problem))
	return issues


func _validate_obstacle(obstacle: ObstacleData, source: String) -> Array[Dictionary]:
	var issues: Array[Dictionary] = []
	if obstacle.collision_shape == null:
		issues.append(_error(source, "no collision_shape — nothing would block movement or shots"))
	if obstacle.intact_points.is_empty():
		issues.append(_error(source, "intact_points is empty — the obstacle would be invisible"))
	if obstacle.destructible and obstacle.max_health <= 0.0:
		issues.append(_error(source, "destructible but max_health is 0 — destroyed on any hit"))
	if not obstacle.destructible and not obstacle.drops.is_empty():
		issues.append(_warning(source,
			"has drops but is not destructible — the drops are unreachable"))
	issues.append_array(_validate_drops(obstacle.drops, source))
	return issues


# --- shared helpers --------------------------------------------------------

func _validate_hit_locations(parts: Array[HitLocationData], mount_ids: Dictionary,
		source: String) -> Array[Dictionary]:
	var issues: Array[Dictionary] = []
	if parts.is_empty():
		issues.append(_error(source, "no hit_locations — nothing can be damaged"))
		return issues
	var seen := {}
	var has_fatal := false
	for i in parts.size():
		var part := parts[i]
		if part == null:
			issues.append(_error(source, "hit_locations[%d] is empty" % i))
			continue
		var label := "hit location '%s'" % (part.id if not part.id.is_empty() else "#%d" % i)
		if part.id.is_empty():
			issues.append(_error(source, "hit_locations[%d] has an empty id" % i))
		elif seen.has(part.id):
			issues.append(_error(source, "duplicate %s" % label))
		else:
			seen[part.id] = true
		if part.hitbox_shape == null:
			issues.append(_error(source, "%s has no hitbox_shape — it can never be hit" % label))
		if part.max_health <= 0.0:
			issues.append(_error(source, "%s has max_health 0 — destroyed immediately" % label))
		match part.on_destroyed:
			Types.DestroyEffect.DESTROY_ACTOR:
				has_fatal = true
			Types.DestroyEffect.DISABLE_WEAPON_MOUNT:
				if part.linked_weapon_mount.is_empty():
					issues.append(_error(source,
						"%s disables a weapon mount but linked_weapon_mount is empty" % label))
				elif not mount_ids.has(part.linked_weapon_mount):
					issues.append(_error(source,
						"%s links to mount '%s', which does not exist" % [
							label, part.linked_weapon_mount]))
			Types.DestroyEffect.SLOW:
				if part.slow_factor <= 0.0 or part.slow_factor >= 1.0:
					issues.append(_warning(source,
						"%s uses SLOW with slow_factor %.2f (expected between 0 and 1)" % [
							label, part.slow_factor]))
	if not has_fatal:
		issues.append(_error(source,
			"no hit location with on_destroyed = DESTROY_ACTOR — this actor can never be killed"))
	return issues


func _validate_drops(drops: Array[DropData], source: String) -> Array[Dictionary]:
	var issues: Array[Dictionary] = []
	for i in drops.size():
		var drop := drops[i]
		if drop == null:
			issues.append(_error(source, "drops[%d] is empty" % i))
			continue
		if drop.pickup == null:
			issues.append(_error(source, "drops[%d] has no pickup assigned" % i))
		if drop.chance <= 0.0:
			issues.append(_warning(source, "drops[%d] has chance 0 — it can never drop" % i))
		if drop.min_count > drop.max_count:
			issues.append(_error(source, "drops[%d] min_count exceeds max_count" % i))
	return issues


## Confirms a behavior script actually extends the expected base class —
## catches assigning, say, an ArmorBehavior to a weapon in the Inspector.
func _check_behavior(script: Script, expected_base: StringName, source: String) -> Array[Dictionary]:
	var issues: Array[Dictionary] = []
	if script == null:
		return issues
	var current := script
	while current != null:
		if current.get_global_name() == expected_base:
			return issues
		current = current.get_base_script()
	issues.append(_error(source, "behavior_script '%s' does not extend %s" % [
		script.resource_path.get_file(), expected_base]))
	return issues


func _collect_ids(mounts: Array[MountPointData], source: String, label: String,
		issues: Array[Dictionary]) -> Dictionary:
	var ids := {}
	for i in mounts.size():
		var mount := mounts[i]
		if mount == null:
			issues.append(_error(source, "%s #%d is empty" % [label, i]))
			continue
		if mount.id.is_empty():
			issues.append(_error(source, "%s #%d has an empty id" % [label, i]))
		elif ids.has(mount.id):
			issues.append(_error(source, "duplicate %s id '%s'" % [label, mount.id]))
		else:
			ids[mount.id] = true
	return ids


func _walk(node: Node) -> Array[Node]:
	var out: Array[Node] = [node]
	for child in node.get_children():
		out.append_array(_walk(child))
	return out


func _error(source: String, message: String) -> Dictionary:
	return {"severity": "error", "source": source, "message": message}


func _warning(source: String, message: String) -> Dictionary:
	return {"severity": "warning", "source": source, "message": message}
