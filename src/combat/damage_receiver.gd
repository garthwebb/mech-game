class_name DamageReceiver
extends Node

## Runtime part-based damage for one actor. Built from Array[HitLocationData]:
## spawns a PartHitbox per part, tracks per-part health, runs incoming damage
## through the equipped armor chain, and reports destruction. The same
## component serves the player, enemies, and (later) destructible obstacles.

signal part_damaged(part: HitLocationData, health: float)
signal part_destroyed(part: HitLocationData)

var actor: Node2D
var parts: Array[HitLocationData] = []
## HitLocationData.id -> current health
var part_health: Dictionary = {}
## Each entry: {"data": ArmorData, "points": float, "behavior": ArmorBehavior or null}
var armor_states: Array[Dictionary] = []

var _hitboxes: Dictionary = {}


## `turret`: optional second frame — parts with attachment == TURRET get
## their hitboxes parented there so they track the aim rotation.
func setup(p_actor: Node2D, p_parts: Array[HitLocationData], p_armor: Array,
		parts_layer: int, turret: Node2D = null) -> void:
	actor = p_actor
	parts = p_parts
	for part in parts:
		part_health[part.id] = part.max_health
		var hitbox := PartHitbox.new()
		hitbox.name = "Hitbox_%s" % part.id
		hitbox.part_id = part.id
		hitbox.receiver = self
		hitbox.collision_layer = parts_layer
		hitbox.collision_mask = 0
		hitbox.monitoring = false
		hitbox.position = part.hitbox_offset
		var shape := CollisionShape2D.new()
		shape.shape = part.hitbox_shape
		hitbox.add_child(shape)
		var parent := actor as Node
		if part.attachment == Types.Attachment.TURRET and turret != null:
			parent = turret
		parent.add_child(hitbox)
		_hitboxes[part.id] = hitbox
	for armor_data: ArmorData in p_armor:
		var state := {"data": armor_data, "points": armor_data.armor_points, "behavior": null}
		if armor_data.behavior_script != null:
			state.behavior = armor_data.behavior_script.new()
		armor_states.append(state)


func apply_damage(packet: DamagePacket, part_id: StringName) -> void:
	var part := _find_part(part_id)
	if part == null or is_destroyed(part_id) or not is_instance_valid(actor):
		return
	for state in armor_states:
		if state.behavior != null:
			packet = state.behavior.modify_damage(packet, state.data, actor)
			if packet == null:
				return  # consumed (reflected, decoyed...)
		packet.amount *= state.data.modifier_for(packet.damage_type)
		if state.points > 0.0 and packet.amount > 0.0:
			var absorbed: float = minf(state.points, packet.amount)
			state.points -= absorbed
			packet.amount -= absorbed
			AudioManager.play(state.data.sfx_hit, actor.global_position)
		if packet.amount <= 0.0:
			return
	part_health[part_id] = maxf(part_health[part_id] - packet.amount, 0.0)
	EventBus.part_damaged.emit(actor, part_id, part_health[part_id], part.max_health)
	part_damaged.emit(part, part_health[part_id])
	if part_health[part_id] <= 0.0:
		_destroy_part(part)


func is_destroyed(part_id: StringName) -> bool:
	return part_health.get(part_id, 0.0) <= 0.0


func armor_points_left() -> float:
	var total := 0.0
	for state in armor_states:
		total += state.points
	return total


## Overall health fraction across all parts (HUD, AI flee decisions).
func total_fraction() -> float:
	var health := 0.0
	var max_health := 0.0
	for part in parts:
		health += part_health[part.id]
		max_health += part.max_health
	return health / max_health if max_health > 0.0 else 0.0


func _destroy_part(part: HitLocationData) -> void:
	var hitbox: PartHitbox = _hitboxes[part.id]
	hitbox.set_deferred(&"monitorable", false)
	hitbox.collision_layer = 0
	EventBus.part_destroyed.emit(actor, part.id)
	part_destroyed.emit(part)


func _find_part(part_id: StringName) -> HitLocationData:
	for part in parts:
		if part.id == part_id:
			return part
	return null
