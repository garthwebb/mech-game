class_name EnemyBase
extends CharacterBody2D

## Generic enemy body driven entirely by EnemyData. Like the player, enemies
## are two frames: the root is the chassis (legs/treads/base, steered with
## walker-style arcs), and the Turret child (hull, weapon mounts, and
## TURRET-attached hitboxes) aims independently. An AIController child is
## added automatically when EnemyData has an ai_profile.

const ENEMY_PARTS_LAYER := 1 << 6  # physics layer 7: enemy_parts
const PROJECTILE_MASK := 1 | (1 << 5)  # world + player_parts
const ACCELERATION := 700.0
const MIN_DRIVE_FACTOR := 0.3

@export var data: EnemyData

var speed_scale := 1.0
var receiver: DamageReceiver
var mounts: Array[WeaponMount] = []
var turret: Node2D
var dead := false

var _chassis_visuals: Node2D
var _leg_polys: Array[Polygon2D] = []
var _leg_bases: Array[Vector2] = []
var _stride_phase := 0.0


func _ready() -> void:
	add_to_group(&"enemies")
	_build_visuals()
	receiver = DamageReceiver.new()
	receiver.name = "DamageReceiver"
	add_child(receiver)
	receiver.setup(self, data.hit_locations, data.armor, ENEMY_PARTS_LAYER, turret)
	receiver.part_destroyed.connect(_on_part_destroyed)
	_build_mounts()
	if data.ai_profile != null:
		var ai := AIController.new()
		ai.name = "AI"
		add_child(ai)


# --- API used by AIController ---------------------------------------------

## Walker steering: rotate the chassis toward the desired world direction
## while driving, so enemies arc like the player instead of skating.
## Pass Vector2.ZERO to brake.
func steer(desired: Vector2, delta: float) -> void:
	var target_velocity := Vector2.ZERO
	if desired != Vector2.ZERO and speed_scale > 0.0 \
			and data.movement_type != Types.MovementType.STATIONARY:
		var dir := desired.normalized()
		rotation = rotate_toward(rotation, dir.angle(), data.turn_speed * delta)
		var forward := Vector2.RIGHT.rotated(rotation)
		var alignment := clampf(forward.dot(dir), MIN_DRIVE_FACTOR, 1.0)
		target_velocity = forward * data.move_speed * speed_scale * alignment
	velocity = velocity.move_toward(target_velocity, ACCELERATION * delta)
	move_and_slide()
	_animate_legs(delta)


func aim_at(point: Vector2, delta: float) -> void:
	aim_angle((point - global_position).angle(), delta)


func aim_angle(angle: float, delta: float, rate_scale := 1.0) -> void:
	turret.global_rotation = rotate_toward(
		turret.global_rotation, angle, data.turn_speed * rate_scale * delta)


func aim_error_to(point: Vector2) -> float:
	return absf(angle_difference(turret.global_rotation, (point - global_position).angle()))


func fire_in_range(dist: float) -> void:
	for mount in mounts:
		if dist <= mount.weapon.fire_range:
			mount.try_fire()


# --- internals -------------------------------------------------------------

func _build_mounts() -> void:
	# Enemies bake in their weapons; mounts sit at evenly spaced offsets on
	# the turret frame. Hit locations can disable them via
	# linked_weapon_mount = "enemy_mount_<i>".
	var count := data.weapons.size()
	for i in count:
		var mount_data := MountPointData.new()
		mount_data.id = StringName("enemy_mount_%d" % i)
		mount_data.offset = Vector2(10, (i - (count - 1) / 2.0) * 14.0)
		var mount := WeaponMount.new()
		mount.name = "Mount_%d" % i
		turret.add_child(mount)
		mount.setup(mount_data, data.weapons[i], self, null, PROJECTILE_MASK)
		mounts.append(mount)


func _animate_legs(delta: float) -> void:
	if _leg_polys.is_empty():
		return
	var speed_fraction := velocity.length() / maxf(data.move_speed, 1.0)
	if speed_fraction > 0.05:
		_stride_phase += delta * TAU * 1.8 * clampf(speed_fraction, 0.3, 1.6)
		var stride := 6.0 * clampf(speed_fraction, 0.0, 1.0)
		for i in _leg_polys.size():
			var phase := _stride_phase + PI * (i % 2)
			_leg_polys[i].position.x = _leg_bases[i].x + sin(phase) * stride
	else:
		for i in _leg_polys.size():
			_leg_polys[i].position.x = lerpf(_leg_polys[i].position.x, _leg_bases[i].x, 10.0 * delta)


func _on_part_destroyed(part: HitLocationData) -> void:
	AudioManager.play(&"part_destroyed", global_position)
	# Placeholder feedback: darken a polygon named after the part, if any.
	var node_name := part.display_name.replace(" ", "")
	for holder: Node in [_chassis_visuals, turret]:
		var visual := holder.get_node_or_null(node_name) as CanvasItem
		if visual != null:
			visual.modulate = Color(0.4, 0.32, 0.3)
			break
	match part.on_destroyed:
		Types.DestroyEffect.SLOW:
			speed_scale *= part.slow_factor
		Types.DestroyEffect.IMMOBILIZE:
			speed_scale = 0.0
		Types.DestroyEffect.DISABLE_WEAPON_MOUNT:
			for mount in mounts:
				if mount.mount_id == part.linked_weapon_mount:
					mount.disable()
		Types.DestroyEffect.DESTROY_ACTOR:
			die()


func die() -> void:
	if dead:
		return
	dead = true
	CombatFX.explosion(get_tree().current_scene, global_position, 50.0)
	AudioManager.play(data.sfx_destroyed, global_position)
	PickupSpawner.spawn_drops(data.drops, global_position, get_tree().current_scene)
	EventBus.actor_destroyed.emit(self)
	queue_free()


func _build_visuals() -> void:
	_chassis_visuals = Node2D.new()
	_chassis_visuals.name = "Chassis"
	add_child(_chassis_visuals)
	turret = Node2D.new()
	turret.name = "Turret"
	add_child(turret)
	var hull := Color(0.72, 0.31, 0.29)
	var dark := Color(0.45, 0.2, 0.19)
	match data.movement_type:
		Types.MovementType.BIPED:
			_add_leg(PackedVector2Array([
				Vector2(-12, -4), Vector2(7, -4), Vector2(12, 0),
				Vector2(7, 4), Vector2(-12, 4)]), dark, Vector2(-2, -14), "LeftLeg")
			_add_leg(PackedVector2Array([
				Vector2(-12, -4), Vector2(7, -4), Vector2(12, 0),
				Vector2(7, 4), Vector2(-12, 4)]), dark, Vector2(-2, 14), "RightLeg")
			_add_poly(turret, PackedVector2Array([
				Vector2(-12, -11), Vector2(8, -11), Vector2(14, 0),
				Vector2(8, 11), Vector2(-12, 11)]), hull)
		Types.MovementType.QUADRUPED:
			for corner in [Vector2(-14, -14), Vector2(-14, 14), Vector2(12, -14), Vector2(12, 14)]:
				_add_leg(_rect_points(Vector2(12, 9)), dark, corner, "")
			_add_ngon(turret, 16.0, 6, hull)
		Types.MovementType.TRACKED:
			_add_poly(_chassis_visuals, _rect_points(Vector2(40, 10)), dark, Vector2(0, -15))
			_add_poly(_chassis_visuals, _rect_points(Vector2(40, 10)), dark, Vector2(0, 15))
			_add_poly(_chassis_visuals, _rect_points(Vector2(34, 20)), hull.darkened(0.2))
			_add_ngon(turret, 11.0, 10, hull)
		Types.MovementType.STATIONARY:
			var base := _add_ngon(_chassis_visuals, 22.0, 8, dark)
			base.name = "Base"
			var gun := _add_ngon(turret, 12.0, 12, hull)
			gun.name = "Gun"


func _add_leg(points: PackedVector2Array, color: Color, at: Vector2, leg_name: String) -> void:
	var poly := _add_poly(_chassis_visuals, points, color, at)
	if not leg_name.is_empty():
		poly.name = leg_name
	_leg_polys.append(poly)
	_leg_bases.append(at)


func _rect_points(size: Vector2) -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(-size.x / 2.0, -size.y / 2.0), Vector2(size.x / 2.0, -size.y / 2.0),
		Vector2(size.x / 2.0, size.y / 2.0), Vector2(-size.x / 2.0, size.y / 2.0),
	])


func _add_ngon(parent: Node2D, radius: float, sides: int, color: Color) -> Polygon2D:
	var points := PackedVector2Array()
	for i in sides:
		points.append(Vector2.from_angle(TAU * i / sides) * radius)
	return _add_poly(parent, points, color)


func _add_poly(parent: Node2D, points: PackedVector2Array, color: Color, at := Vector2.ZERO) -> Polygon2D:
	var poly := Polygon2D.new()
	poly.polygon = points
	poly.color = color
	poly.position = at
	parent.add_child(poly)
	return poly
