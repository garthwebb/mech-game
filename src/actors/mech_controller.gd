class_name MechController
extends CharacterBody2D

## Player mech with two-frame locomotion. The root node is the LEGS frame:
## WASD/arrows express a world-space intent direction, and the legs always
## arc around to face it and drive forward — never an automatic reverse —
## so a W-to-A transition reads as a turning arc instead of skating
## sideways. Holding `reverse` (Shift) explicitly backs the mech into the
## intent direction instead, for tight spaces. The Torso child (weapons,
## hitboxes for turret-attached parts) tracks the cursor independently.
##
## Weapon groups: fire_primary (LMB) fires the first equipped mount plus any
## beyond the second; fire_secondary (RMB) fires the second.

const PLAYER_PARTS_LAYER := 1 << 5  # physics layer 6: player_parts
const PROJECTILE_MASK := 1 | (1 << 6)  # world + enemy_parts

## Even fully misaligned legs keep this fraction of drive while pivoting, so
## a W-to-A transition reads as an arc instead of stop-and-turn.
const MIN_DRIVE_FACTOR := 0.3
## rotate_toward is ambiguous exactly at 180 degrees off; nudge the target
## angle by this much to force a consistent turn direction instead of a
## stall or coin-flip.
const TURN_TIE_BREAK := 0.01

@export var data: MechData
@export var run_multiplier := 1.55
@export var reverse_speed_factor := 0.6

## Product of destroyed-part slow factors; 0 when immobilized.
var speed_scale := 1.0
var receiver: DamageReceiver
var power_core: PowerCore
var mounts: Array[WeaponMount] = []
var dead := false

var _left_leg_base := Vector2.ZERO
var _right_leg_base := Vector2.ZERO
var _stride_phase := 0.0
var _last_step := 0

@onready var _torso: Node2D = $Torso
@onready var _left_leg: Polygon2D = $Legs/LeftLeg
@onready var _right_leg: Polygon2D = $Legs/RightLeg


func _ready() -> void:
	add_to_group(&"player")
	# The loadout screen's chosen chassis wins over the scene's default.
	if GameState.chassis != null:
		data = GameState.chassis
	_left_leg_base = _left_leg.position
	_right_leg_base = _right_leg.position
	power_core = PowerCore.new()
	power_core.name = "PowerCore"
	add_child(power_core)
	power_core.setup(data)
	receiver = DamageReceiver.new()
	receiver.name = "DamageReceiver"
	add_child(receiver)
	receiver.setup(self, data.hit_locations, GameState.armor_loadout.values(),
		PLAYER_PARTS_LAYER, _torso)
	receiver.part_destroyed.connect(_on_part_destroyed)
	_build_mounts()


func _physics_process(delta: float) -> void:
	if dead:
		return
	var input := Input.get_vector(&"move_left", &"move_right", &"move_up", &"move_down")
	var reversing := Input.is_action_pressed(&"reverse")
	var target_velocity := Vector2.ZERO
	if input != Vector2.ZERO and speed_scale > 0.0:
		var desired := input.normalized()
		# Reversing faces the legs away from the intent and drives backward
		# into it; otherwise the legs always arc to face the intent directly.
		var face_angle := (-desired).angle() if reversing else desired.angle()
		var turn_delta := angle_difference(rotation, face_angle)
		if is_equal_approx(absf(turn_delta), PI):
			face_angle += TURN_TIE_BREAK  # dead-ahead-behind: pick a side
		rotation = rotate_toward(rotation, face_angle, effective_legs_turn() * delta)
		var forward := Vector2.RIGHT.rotated(rotation)
		var drive_dir := -forward if reversing else forward
		var alignment := clampf(drive_dir.dot(desired), MIN_DRIVE_FACTOR, 1.0)
		var speed := data.move_speed * speed_scale
		if reversing:
			speed *= reverse_speed_factor
		elif Input.is_action_pressed(&"run"):
			speed *= run_multiplier
		target_velocity = drive_dir * speed * alignment

	var rate := effective_acceleration()
	if target_velocity.length_squared() < velocity.length_squared():
		rate *= data.brake_multiplier
	velocity = velocity.move_toward(target_velocity, rate * delta)
	move_and_slide()

	var to_cursor := get_global_mouse_position() - global_position
	if to_cursor.length_squared() > 1.0:
		_torso.global_rotation = rotate_toward(
			_torso.global_rotation, to_cursor.angle(), data.turn_speed * delta)

	if Input.is_action_pressed(&"fire_primary"):
		for i in mounts.size():
			if i != 1:
				mounts[i].try_fire()
	if Input.is_action_pressed(&"fire_secondary") and mounts.size() > 1:
		mounts[1].try_fire()

	_animate_legs(delta)


## Momentum model: acceleration falls off with total mass, so a laden heavy
## chassis takes longer to reach top speed and to shed it.
func effective_acceleration() -> float:
	if data == null:
		return 900.0
	return data.acceleration * _mass_factor()


## Legs turn rate falls off with total mass too: heavy loadouts widen the
## turning circle.
func effective_legs_turn() -> float:
	return data.legs_turn_speed * _mass_factor()


func _mass_factor() -> float:
	var total_weight := data.base_weight + GameState.loadout_weight()
	return data.base_weight / maxf(total_weight, 1.0)


func _build_mounts() -> void:
	for mount_data in data.weapon_mounts:
		var weapon: WeaponData = GameState.weapon_loadout.get(mount_data.id)
		if weapon == null:
			continue
		var mount := WeaponMount.new()
		mount.name = "Mount_%s" % mount_data.id
		_torso.add_child(mount)
		mount.setup(mount_data, weapon, self, power_core, PROJECTILE_MASK)
		mounts.append(mount)


func _animate_legs(delta: float) -> void:
	var speed_fraction := velocity.length() / maxf(data.move_speed, 1.0)
	if speed_fraction > 0.05:
		_stride_phase += delta * TAU * 1.8 * clampf(speed_fraction, 0.3, 1.6)
		var stride := 7.0 * clampf(speed_fraction, 0.0, 1.0)
		_left_leg.position.x = _left_leg_base.x + sin(_stride_phase) * stride
		_right_leg.position.x = _right_leg_base.x + sin(_stride_phase + PI) * stride
		var step := floori(_stride_phase / PI)
		if step != _last_step:
			_last_step = step
			AudioManager.play(data.sfx_footstep, global_position)
	else:
		_left_leg.position.x = lerpf(_left_leg.position.x, _left_leg_base.x, 10.0 * delta)
		_right_leg.position.x = lerpf(_right_leg.position.x, _right_leg_base.x, 10.0 * delta)


func _on_part_destroyed(part: HitLocationData) -> void:
	AudioManager.play(&"part_destroyed", global_position)
	# Placeholder visual feedback: darken the matching polygon if one exists
	# (e.g. "Left Leg" -> Legs/LeftLeg). Real per-part damage frames come
	# with the sprite pass.
	var node_name := part.display_name.replace(" ", "")
	for holder: Node in [$Legs, _torso]:
		var visual := holder.get_node_or_null(node_name) as CanvasItem
		if visual != null:
			visual.modulate = Color(0.35, 0.3, 0.3)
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
			_die()


func _die() -> void:
	if dead:
		return
	dead = true
	velocity = Vector2.ZERO
	modulate = Color(0.4, 0.35, 0.35)
	for mount in mounts:
		mount.disabled = true
	CombatFX.explosion(get_tree().current_scene, global_position, 60.0)
	AudioManager.play(&"mech_destroyed", global_position)
	EventBus.actor_destroyed.emit(self)
	EventBus.mission_failed.emit()
