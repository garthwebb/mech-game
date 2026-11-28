extends Node2D

## Mission scene shell: spawns enemies at EnemySpawn markers, wires the HUD,
## tracks the win condition (all spawned enemies destroyed), and hands off
## to the debrief screen on either outcome.

const ENEMY_SCENE := preload("res://scenes/actors/enemy_base.tscn")
const DEBRIEF_SCENE := "res://scenes/screens/debrief.tscn"

var _enemies_total := 0
var _enemies_remaining := 0
var _mission_over := false
var _start_time_msec := 0


func _enter_tree() -> void:
	# Runs before any child _ready. Direct mission runs (F6 in the editor)
	# get a default loadout so the scene works without the loadout screen.
	if GameState.chassis == null:
		GameState.chassis = load("res://content/chassis/vanguard.tres")
		GameState.weapon_loadout = {
			&"left_pod": load("res://content/weapons/light_machine_gun.tres"),
			&"right_pod": load("res://content/weapons/laser.tres"),
		}
		GameState.armor_loadout = {
			&"hull": load("res://content/armor/light_armor.tres"),
		}


func _ready() -> void:
	_start_time_msec = Time.get_ticks_msec()
	_spawn_enemies()
	if _enemies_total == 0:
		# The win check only runs on enemy death, so a map with no enemies
		# would hang forever. Not auto-winning: a future objective type
		# (survive, reach the exit) may legitimately have no enemies, and
		# content_forge's map validation flags this at authoring time.
		push_warning("Mission map has no enemy spawns — destroy-all-enemies cannot complete.")
	$HUD.set_player($PlayerMech)
	EventBus.mission_failed.connect(_on_mission_failed)
	EventBus.actor_destroyed.connect(_on_actor_destroyed)
	$PauseMenu.abort_requested.connect(_on_mission_failed)
	if "--autotest" in OS.get_cmdline_user_args():
		_autotest()


func _spawn_enemies() -> void:
	for spawn: EnemySpawn in get_tree().get_nodes_in_group(&"enemy_spawns"):
		if spawn.data == null:
			push_warning("EnemySpawn '%s' has no EnemyData assigned" % spawn.name)
			continue
		var scene := spawn.data.scene if spawn.data.scene != null else ENEMY_SCENE
		var enemy: EnemyBase = scene.instantiate()
		enemy.data = spawn.data
		# Position before add_child: the physics body must never exist at the
		# origin, even for one tick, or it shoves whatever spawns there.
		enemy.position = spawn.global_position
		enemy.rotation = spawn.global_rotation
		add_child(enemy)
		_enemies_total += 1
		_enemies_remaining += 1


func _on_actor_destroyed(actor: Node2D) -> void:
	if actor is EnemyBase:
		_enemies_remaining -= 1
		if _enemies_remaining <= 0:
			_end_mission(true)


func _on_mission_failed() -> void:
	_end_mission(false)


func _end_mission(won: bool) -> void:
	if _mission_over:
		return
	_mission_over = true
	# Defensive: the paused flag is global, and a paused tree would stall the
	# handoff timer below and freeze the debrief screen.
	get_tree().paused = false
	if won:
		EventBus.mission_completed.emit()
	GameState.last_mission_won = won
	GameState.last_mission_duration = (Time.get_ticks_msec() - _start_time_msec) / 1000.0
	GameState.last_enemies_destroyed = _enemies_total - maxi(_enemies_remaining, 0)
	GameState.last_enemies_total = _enemies_total
	await get_tree().create_timer(2.0).timeout
	get_tree().change_scene_to_file(DEBRIEF_SCENE)


## Headless combat smoke test (`-- --autotest`): deterministic damage-pipeline
## checks on the first enemy, then a second of live trigger-held fire.
func _autotest() -> void:
	EventBus.part_damaged.connect(_print_part_damage)
	await get_tree().create_timer(0.2).timeout
	var enemies := get_tree().get_nodes_in_group(&"enemies")
	print("[autotest] enemies spawned: %d" % enemies.size())
	var enemy: EnemyBase = enemies[0]
	var leg_hit := DamagePacket.new()
	leg_hit.amount = 25.0
	enemy.receiver.apply_damage(leg_hit, &"left_leg")
	print("[autotest] leg destroyed: %s | enemy speed_scale: %.2f" % [
		enemy.receiver.is_destroyed(&"left_leg"), enemy.speed_scale])
	var core_hit := DamagePacket.new()
	core_hit.amount = 60.0
	enemy.receiver.apply_damage(core_hit, &"core")
	await get_tree().process_frame
	await get_tree().process_frame
	print("[autotest] after core kill, enemies: %d" % get_tree().get_nodes_in_group(&"enemies").size())
	Input.action_press(&"fire_primary")
	# Sample mid-burst: proves the content sfx ids actually reach AudioManager
	# during real gameplay, not just in isolation.
	await get_tree().create_timer(0.3).timeout
	var voices_while_firing := AudioManager.active_voice_count()
	await get_tree().create_timer(0.7).timeout
	Input.action_release(&"fire_primary")
	print("[autotest] audio voices while firing: %d (expect > 0)" % voices_while_firing)
	var player: MechController = $PlayerMech
	print("[autotest] after 1s primary fire: %s ammo %d/%d | power %.0f/%.0f" % [
		player.mounts[0].weapon.display_name, player.mounts[0].ammo,
		player.mounts[0].weapon.max_ammo, player.power_core.power, player.power_core.capacity])
	# Locomotion: W then A — legs should rotate toward each intent and the
	# path should curve rather than snap sideways.
	var start := player.global_position
	Input.action_press(&"move_up")
	await get_tree().create_timer(0.8).timeout
	Input.action_release(&"move_up")
	var after_up := player.global_position
	var facing_up := rad_to_deg(player.rotation)
	Input.action_press(&"move_left")
	await get_tree().create_timer(1.0).timeout
	Input.action_release(&"move_left")
	print("[autotest] locomotion: %v -> W %v (legs %.0f deg) -> A %v (legs %.0f deg)" % [
		start, after_up, facing_up, player.global_position, rad_to_deg(player.rotation)])
	# AI: park in the far scout's detection range; it should engage and land
	# hits within a few seconds.
	player.global_position = Vector2(150, 100)
	player.velocity = Vector2.ZERO
	var health_before := player.receiver.total_fraction()
	var armor_before := player.receiver.armor_points_left()
	await get_tree().create_timer(1.5).timeout
	for foe: EnemyBase in get_tree().get_nodes_in_group(&"enemies"):
		var ai: AIController = foe.get_node_or_null("AI")
		if ai != null:
			print("[autotest] %s AI state: %s" % [foe.data.id, AIController.State.keys()[ai.state]])
	if is_instance_valid(player) and not player.dead:
		print("[autotest] AI fire: player health %.2f -> %.2f | armor %.0f -> %.0f" % [
			health_before, player.receiver.total_fraction(),
			armor_before, player.receiver.armor_points_left()])
	else:
		print("[autotest] AI fire: player destroyed during engagement window")
		return

	# Obstacles: an indestructible boulder shrugs off damage forever; a
	# destructible tree dies and disappears within a couple frames.
	var boulder := get_node("Map/Boulder1") as Obstacle
	var boulder_hit := DamagePacket.new()
	boulder_hit.amount = 9999.0
	boulder.take_damage(boulder_hit)
	print("[autotest] indestructible boulder after 9999 dmg: dead=%s (expect false)" % boulder.dead)

	# Bullets (ballistic, not hitscan) must stop at both indestructible and
	# destructible obstacles, not pass through them.
	print("[autotest] bullet vs boulder: %s (expect stopped)" % (
		"stopped" if await _fire_and_check_stopped(player, boulder.global_position) else "PASSED THROUGH"))
	var tree2 := get_node("Map/Tree2") as Obstacle
	var tree2_health_before := tree2.health
	print("[autotest] bullet vs tree: %s, tree health %.0f -> %.0f (expect stopped, one hit's damage)" % [
		"stopped" if await _fire_and_check_stopped(player, tree2.global_position) else "PASSED THROUGH",
		tree2_health_before, tree2.health])

	var tree := get_node("Map/Tree1") as Obstacle
	tree.take_damage(boulder_hit)
	await get_tree().process_frame
	# tree.tres defines destroyed_points (a stump), so it stays in the scene
	# with collision disabled rather than vanishing — that's by design.
	print("[autotest] destructible tree after lethal hit: dead=%s (expect true), collision disabled=%s (expect true)" % [
		tree.dead, tree._shape.disabled])

	# Supply crate: destroy it and confirm it drops a pickup, then confirm
	# walking over the pickup refills ammo end-to-end.
	player.mounts[0].ammo = 50
	var pickups_before := get_tree().get_nodes_in_group(&"pickups").size()
	var crate := get_node("Map/SupplyCrate1") as Obstacle
	var crate_pos := crate.global_position
	var crate_hit := DamagePacket.new()
	crate_hit.amount = 9999.0
	crate.take_damage(crate_hit)
	await get_tree().process_frame
	var pickups_after := get_tree().get_nodes_in_group(&"pickups").size()
	print("[autotest] crate destroyed: pickups on ground %d -> %d (expect +1)" % [pickups_before, pickups_after])
	player.global_position = crate_pos
	await get_tree().create_timer(0.3).timeout
	print("[autotest] ammo after walking over crate drop: %d (expect 100, i.e. 50+50)" % player.mounts[0].ammo)
	print("[autotest] pickups remaining after collection: %d (expect %d, i.e. crate's collected, others untouched)" % [
		get_tree().get_nodes_in_group(&"pickups").size(), pickups_after - 1])

	# Win condition: destroy every remaining enemy and confirm the mission
	# hands off to the debrief screen with the right result.
	print("[autotest] enemies remaining before final kill: %d (expect %d)" % [
		_enemies_remaining, get_tree().get_nodes_in_group(&"enemies").size()])
	for foe: EnemyBase in get_tree().get_nodes_in_group(&"enemies").duplicate():
		foe.die()
	print("[autotest] mission_over=%s won=%s (expect true, true)" % [_mission_over, GameState.last_mission_won])
	print("[autotest] result: %d/%d destroyed in %.1fs" % [
		GameState.last_enemies_destroyed, GameState.last_enemies_total, GameState.last_mission_duration])


func _print_part_damage(actor: Node2D, part_id: StringName, health: float, max_health: float) -> void:
	print("  [hit] %s/%s: %.0f/%.0f" % [actor.name, part_id, health, max_health])


## Fires the player's first mount (LMG, ballistic) at a nearby world point
## and reports whether *that specific bullet* was stopped well short of its
## fire_range (i.e. by something in the way) rather than sailing past it.
## Tracks the one projectile spawned by this call — other stray projectiles
## in flight from earlier test steps must not confuse the result.
func _fire_and_check_stopped(player: MechController, target_pos: Vector2) -> bool:
	# Position, aim, and fire synchronously with no awaited frame in between —
	# otherwise the torso's automatic mouse-tracking (in _physics_process)
	# nudges it off-axis before the shot actually goes out, making this flaky.
	player.velocity = Vector2.ZERO
	player.global_position = target_pos - Vector2(150, 0)
	player.get_node("Torso").global_rotation = 0.0
	player.mounts[0].global_rotation = 0.0
	# Compensate for the mount's own offset so the muzzle lines up exactly
	# with the target's y.
	player.global_position.y -= player.mounts[0].global_position.y - target_pos.y
	# This mount may still be on its fire-rate cooldown from an earlier test
	# shot; force it ready so try_fire() actually fires this call.
	player.mounts[0]._cooldown = 0.0
	var before := {}
	for child in get_children():
		if child is Projectile:
			before[child] = true
	player.mounts[0].try_fire()
	var bullet: Projectile = null
	for child in get_children():
		if child is Projectile and not before.has(child):
			bullet = child
			break
	if bullet == null:
		return false
	for i in 25:
		if not is_instance_valid(bullet):
			return true
		await get_tree().physics_frame
	return not is_instance_valid(bullet)
