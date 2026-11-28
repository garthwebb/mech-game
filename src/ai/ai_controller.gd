class_name AIController
extends Node

## Shared enemy AI: one state machine for every enemy type, tuned per enemy
## by AIProfileData — no per-type AI scripts. Attach as a child of EnemyBase
## (done automatically when EnemyData has an ai_profile).
##
## PATROL  — loiter around the spawn point (or stand/scan for turrets)
## ENGAGE  — hold preferred range with a slow strafe, aim the turret, fire
##           when lined up, in weapon range, and with line of sight
## FLEE    — run from the target when health drops below the flee fraction
##           (stationary enemies never flee)

enum State { PATROL, ENGAGE, FLEE }

var state := State.PATROL
var enemy: EnemyBase
var profile: AIProfileData

var _home_position := Vector2.ZERO
var _home_rotation := 0.0
var _patrol_target := Vector2.ZERO
var _patrol_wait := 0.0
var _strafe_sign := 1.0
var _strafe_timer := 2.0
var _scan_time := 0.0
var _target: Node2D


func _ready() -> void:
	enemy = get_parent()
	profile = enemy.data.ai_profile
	_home_position = enemy.global_position
	_home_rotation = enemy.rotation
	_patrol_target = _home_position
	_strafe_timer = randf_range(1.5, 3.5)


func _physics_process(delta: float) -> void:
	if enemy.dead:
		return
	_target = get_tree().get_first_node_in_group(&"player")
	var target_ok: bool = _target != null and is_instance_valid(_target) and not _target.dead
	var dist := INF
	var seen := false
	if target_ok:
		dist = enemy.global_position.distance_to(_target.global_position)
		seen = dist <= profile.detection_range and _has_los()
	match state:
		State.PATROL:
			_patrol(delta)
			if seen:
				state = State.ENGAGE
		State.ENGAGE:
			if not target_ok or dist > profile.detection_range * 1.4:
				state = State.PATROL
			elif _should_flee():
				state = State.FLEE
			else:
				_engage(dist, delta)
		State.FLEE:
			if not target_ok or dist > profile.detection_range * 1.6:
				state = State.PATROL
			else:
				enemy.steer(enemy.global_position - _target.global_position, delta)


func _patrol(delta: float) -> void:
	if enemy.data.movement_type == Types.MovementType.STATIONARY:
		# Idle scan: sweep the turret around the mounting direction.
		_scan_time += delta
		enemy.aim_angle(_home_rotation + sin(_scan_time * 0.7) * 0.9, delta, 0.5)
		return
	match profile.patrol_style:
		Types.PatrolStyle.NONE:
			enemy.steer(Vector2.ZERO, delta)
		_:
			# LOITER (WAYPOINTS falls back to loiter until maps define paths).
			if _patrol_wait > 0.0:
				_patrol_wait -= delta
				enemy.steer(Vector2.ZERO, delta)
			elif enemy.global_position.distance_to(_patrol_target) < 30.0:
				_patrol_wait = profile.patrol_pause
				_patrol_target = _home_position \
					+ Vector2.from_angle(randf() * TAU) * randf_range(50.0, profile.patrol_radius)
			else:
				enemy.steer(_patrol_target - enemy.global_position, delta)


func _engage(dist: float, delta: float) -> void:
	var desired := Vector2.ZERO
	if enemy.data.movement_type != Types.MovementType.STATIONARY:
		var away := enemy.global_position - _target.global_position
		if dist > profile.preferred_range * 1.1:
			desired = -away
		elif dist < profile.preferred_range * 0.7:
			desired = away
		else:
			_strafe_timer -= delta
			if _strafe_timer <= 0.0:
				_strafe_sign = -_strafe_sign
				_strafe_timer = randf_range(1.5, 3.5)
			desired = away.orthogonal() * _strafe_sign
	enemy.steer(desired, delta)
	enemy.aim_at(_target.global_position, delta)
	if enemy.aim_error_to(_target.global_position) <= deg_to_rad(profile.aim_tolerance_degrees) \
			and _has_los():
		enemy.fire_in_range(dist)


func _should_flee() -> bool:
	return profile.flee_health_fraction > 0.0 \
		and enemy.data.movement_type != Types.MovementType.STATIONARY \
		and enemy.receiver.total_fraction() < profile.flee_health_fraction


func _has_los() -> bool:
	var query := PhysicsRayQueryParameters2D.create(
		enemy.global_position, _target.global_position, 1)  # world layer only
	return enemy.get_world_2d().direct_space_state.intersect_ray(query).is_empty()
