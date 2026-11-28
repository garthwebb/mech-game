extends CanvasLayer

## In-mission HUD: part-health paper-doll, power/armor bars, per-mount ammo,
## enemy count. Rows are built from the player's actual parts and mounts, so
## any chassis/loadout works. Polls each frame — simple and stateless.

var player: MechController

@onready var _parts_box: VBoxContainer = %PartsBox
@onready var _power_bar: ProgressBar = %PowerBar
@onready var _brownout_label: Label = %BrownoutLabel
@onready var _armor_bar: ProgressBar = %ArmorBar
@onready var _ammo_box: VBoxContainer = %AmmoBox
@onready var _enemies_label: Label = %EnemiesLabel

var _part_bars: Dictionary = {}
var _part_labels: Dictionary = {}
var _ammo_labels: Dictionary = {}


func set_player(p_player: MechController) -> void:
	player = p_player
	for part in player.receiver.parts:
		var row := HBoxContainer.new()
		var label := Label.new()
		label.text = part.display_name
		label.custom_minimum_size = Vector2(130, 0)
		var bar := ProgressBar.new()
		bar.custom_minimum_size = Vector2(110, 12)
		bar.max_value = part.max_health
		bar.value = part.max_health
		bar.show_percentage = false
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(label)
		row.add_child(bar)
		_parts_box.add_child(row)
		_part_bars[part.id] = bar
		_part_labels[part.id] = label
	var max_armor := 0.0
	for state in player.receiver.armor_states:
		max_armor += state.data.armor_points
	_armor_bar.max_value = maxf(max_armor, 1.0)
	for mount in player.mounts:
		if mount.weapon.resource_type == Types.WeaponResource.AMMO:
			var label := Label.new()
			_ammo_box.add_child(label)
			_ammo_labels[mount] = label


func _process(_delta: float) -> void:
	if player == null or not is_instance_valid(player):
		return
	for part in player.receiver.parts:
		var health: float = player.receiver.part_health[part.id]
		var fraction := health / part.max_health
		var bar: ProgressBar = _part_bars[part.id]
		bar.value = health
		bar.modulate = Color(1.0, 0.35, 0.3).lerp(Color(0.6, 1.0, 0.6), fraction)
		if fraction <= 0.0:
			_part_labels[part.id].modulate = Color(0.55, 0.4, 0.4)
	_power_bar.max_value = player.power_core.capacity
	_power_bar.value = player.power_core.power
	_brownout_label.visible = player.power_core.browned_out
	_armor_bar.value = player.receiver.armor_points_left()
	for mount: WeaponMount in _ammo_labels:
		var label: Label = _ammo_labels[mount]
		label.text = "%s  %d" % [mount.weapon.display_name, mount.ammo]
		if mount.disabled:
			label.modulate = Color(0.55, 0.4, 0.4)
		elif mount.ammo <= 0:
			label.modulate = Color(0.9, 0.6, 0.3)
	_enemies_label.text = "ENEMIES: %d" % get_tree().get_nodes_in_group(&"enemies").size()
