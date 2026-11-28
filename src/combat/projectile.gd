class_name Projectile
extends Area2D

## Generic traveling projectile. Damage, speed, range, AoE, and color all
## come from WeaponData; bespoke flight/impact logic comes from the weapon's
## behavior instance (shared with its mount).

var weapon: WeaponData
var shooter: Node2D
var behavior: WeaponBehavior
var direction := Vector2.RIGHT

var _traveled := 0.0
var _spent := false


func setup(p_weapon: WeaponData, p_shooter: Node2D, p_behavior: WeaponBehavior,
		from: Vector2, dir: Vector2, mask: int) -> void:
	weapon = p_weapon
	shooter = p_shooter
	behavior = p_behavior
	global_position = from
	direction = dir
	rotation = dir.angle()
	collision_mask = mask
	modulate = CombatFX.color_for(weapon.damage_type)


## Movement is a per-frame raycast sweep rather than Area2D monitoring
## signals: body_entered does not reliably fire against StaticBody2D in
## this project's physics setup (confirmed in isolation — Area-vs-Area
## detection works, Area-vs-Body does not), so obstacles were never hit.
## A raycast each frame is also what hitscan already uses successfully, is
## pixel-accurate, and can't tunnel through thin colliders at high speed.
func _physics_process(delta: float) -> void:
	var step := weapon.projectile_speed * delta
	var from := global_position
	var to := from + direction * step
	var query := PhysicsRayQueryParameters2D.create(from, to, collision_mask)
	query.collide_with_areas = true
	query.collide_with_bodies = true
	var hit := get_world_2d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		global_position = hit.position
		_traveled += from.distance_to(hit.position)
		_impact(hit.collider)
		return
	global_position = to
	_traveled += step
	if behavior != null:
		behavior.on_projectile_update(self, delta)
	if _traveled >= weapon.fire_range:
		queue_free()


func make_packet() -> DamagePacket:
	# The shooter can die while this projectile is in flight.
	var source := shooter if is_instance_valid(shooter) else null
	return DamagePacket.from_weapon(weapon, source, global_position, direction)


## `target` is the PartHitbox or Obstacle struck (never null: only called
## when the sweep in _physics_process found a hit).
func _impact(target: Object) -> void:
	if _spent:
		return
	_spent = true
	if behavior != null:
		behavior.on_impact(self, target)
	if weapon.aoe_radius > 0.0:
		_explode()
	elif target is PartHitbox:
		target.receiver.apply_damage(make_packet(), target.part_id)
		CombatFX.hit_spark(get_tree().current_scene, global_position, modulate)
	elif target is Obstacle:
		target.take_damage(make_packet())
		CombatFX.hit_spark(get_tree().current_scene, global_position, CombatFX.NEUTRAL_HIT_COLOR)
	else:
		CombatFX.hit_spark(get_tree().current_scene, global_position, CombatFX.NEUTRAL_HIT_COLOR)
	AudioManager.play(weapon.sfx_impact, global_position)
	queue_free()


func _explode() -> void:
	CombatFX.explosion(get_tree().current_scene, global_position, weapon.aoe_radius)
	var query := PhysicsShapeQueryParameters2D.new()
	var circle := CircleShape2D.new()
	circle.radius = weapon.aoe_radius
	query.shape = circle
	query.transform = Transform2D(0.0, global_position)
	query.collision_mask = collision_mask
	query.collide_with_areas = true
	query.collide_with_bodies = true
	# Damage the nearest surviving part per receiver (not every part in
	# range), plus any destructible obstacles caught in the blast.
	var nearest_by_receiver := {}
	var hit_obstacles := {}
	for result in get_world_2d().direct_space_state.intersect_shape(query, 32):
		var collider: Object = result.collider
		if collider is PartHitbox and not collider.receiver.is_destroyed(collider.part_id):
			var dist: float = collider.global_position.distance_squared_to(global_position)
			var entry: Variant = nearest_by_receiver.get(collider.receiver)
			if entry == null or dist < entry.dist:
				nearest_by_receiver[collider.receiver] = {"part": collider, "dist": dist}
		elif collider is Obstacle:
			hit_obstacles[collider] = true
	for entry in nearest_by_receiver.values():
		var hitbox: PartHitbox = entry.part
		hitbox.receiver.apply_damage(make_packet(), hitbox.part_id)
	for obstacle: Obstacle in hit_obstacles:
		obstacle.take_damage(make_packet())
