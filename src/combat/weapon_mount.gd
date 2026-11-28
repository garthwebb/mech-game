class_name WeaponMount
extends Node2D

## Runtime firing state for one equipped weapon on one mount point: ammo or
## power draw, cooldown, behavior hooks, projectile/hitscan delivery, and the
## placeholder barrel visual. Used by both the player and enemies.

const PROJECTILE_SCENE := preload("res://scenes/combat/projectile.tscn")

## Barrel visual size by bulk (also sets the muzzle distance).
const BARREL_SIZES := {
	Types.Bulk.COMPACT: Vector2(22, 4),
	Types.Bulk.STANDARD: Vector2(30, 6),
	Types.Bulk.BULKY: Vector2(40, 8),
}

var mount_id: StringName
var weapon: WeaponData
var shooter: Node2D
## null = free energy (used by enemies until they get cores of their own).
var power_core: PowerCore
var projectile_mask := 1
var ammo := 0
var disabled := false

var _cooldown := 0.0
var _behavior: WeaponBehavior
var _barrel_length := 22.0


func setup(mount: MountPointData, p_weapon: WeaponData, p_shooter: Node2D,
		p_core: PowerCore, p_mask: int) -> void:
	mount_id = mount.id
	position = mount.offset
	weapon = p_weapon
	shooter = p_shooter
	power_core = p_core
	projectile_mask = p_mask
	ammo = weapon.max_ammo
	if weapon.behavior_script != null:
		_behavior = weapon.behavior_script.new()
	_build_barrel_visual()


func _process(delta: float) -> void:
	_cooldown = maxf(_cooldown - delta, 0.0)


## Fire toward the mount's current facing. Returns true if a shot happened.
func try_fire() -> bool:
	if disabled or _cooldown > 0.0:
		return false
	if weapon.resource_type == Types.WeaponResource.AMMO:
		if ammo < weapon.ammo_per_shot:
			AudioManager.play(weapon.sfx_empty, global_position)
			_cooldown = 0.3
			return false
		ammo -= weapon.ammo_per_shot
	elif power_core != null and not power_core.try_draw(weapon.energy_per_shot):
		AudioManager.play(weapon.sfx_empty, global_position)
		_cooldown = 0.3
		return false
	_cooldown = 1.0 / maxf(weapon.fire_rate, 0.01)
	if _behavior != null and not _behavior.on_fire(weapon, shooter):
		return true  # behavior replaced the default delivery
	var dir := Vector2.RIGHT.rotated(global_rotation)
	dir = dir.rotated(deg_to_rad(randf_range(-weapon.spread_degrees, weapon.spread_degrees) / 2.0))
	if weapon.projectile_speed <= 0.0:
		_fire_hitscan(dir)
	else:
		_fire_projectile(dir)
	AudioManager.play(weapon.sfx_fire, global_position)
	return true


## Called when the linked hit location is destroyed.
func disable() -> void:
	disabled = true
	modulate = Color(0.35, 0.3, 0.3)


func muzzle_position() -> Vector2:
	return global_position + Vector2.RIGHT.rotated(global_rotation) * _barrel_length


func _fire_projectile(dir: Vector2) -> void:
	var scene := weapon.projectile_scene if weapon.projectile_scene != null else PROJECTILE_SCENE
	var projectile: Projectile = scene.instantiate()
	projectile.setup(weapon, shooter, _behavior, muzzle_position(), dir, projectile_mask)
	shooter.get_tree().current_scene.add_child(projectile)


func _fire_hitscan(dir: Vector2) -> void:
	var from := muzzle_position()
	var to := from + dir * weapon.fire_range
	var query := PhysicsRayQueryParameters2D.create(from, to, projectile_mask)
	query.collide_with_areas = true
	var hit := shooter.get_world_2d().direct_space_state.intersect_ray(query)
	var end := to
	if not hit.is_empty():
		end = hit.position
		var collider: Object = hit.collider
		if collider is PartHitbox:
			collider.receiver.apply_damage(
				DamagePacket.from_weapon(weapon, shooter, end, dir), collider.part_id)
			CombatFX.hit_spark(shooter.get_tree().current_scene, end, CombatFX.color_for(weapon.damage_type))
		elif collider is Obstacle:
			collider.take_damage(DamagePacket.from_weapon(weapon, shooter, end, dir))
			CombatFX.hit_spark(shooter.get_tree().current_scene, end, CombatFX.NEUTRAL_HIT_COLOR)
		else:
			CombatFX.hit_spark(shooter.get_tree().current_scene, end, CombatFX.NEUTRAL_HIT_COLOR)
		AudioManager.play(weapon.sfx_impact, end)
	CombatFX.beam(shooter.get_tree().current_scene, from, end,
		CombatFX.color_for(weapon.damage_type))


func _build_barrel_visual() -> void:
	var size: Vector2 = BARREL_SIZES[weapon.bulk]
	_barrel_length = size.x
	var barrel := Polygon2D.new()
	barrel.name = "Barrel"
	barrel.polygon = PackedVector2Array([
		Vector2(0, -size.y / 2.0), Vector2(size.x, -size.y / 2.0),
		Vector2(size.x, size.y / 2.0), Vector2(0, size.y / 2.0),
	])
	barrel.color = Color(0.176, 0.2, 0.231)
	add_child(barrel)
