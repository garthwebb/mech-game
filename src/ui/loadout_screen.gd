extends Control

## Loadout screen: pick a chassis, fill its mounts within per-mount bulk
## limits and total carry weight, then launch. All choices come from
## ContentDB, so new chassis/weapon/armor .tres files appear automatically.

const MISSION_SCENE := "res://scenes/screens/mission.tscn"

@onready var _chassis_list: ItemList = %ChassisList
@onready var _chassis_info: Label = %ChassisInfo
@onready var _weapon_mounts_box: VBoxContainer = %WeaponMounts
@onready var _armor_mounts_box: VBoxContainer = %ArmorMounts
@onready var _weight_label: Label = %WeightLabel
@onready var _weight_bar: ProgressBar = %WeightBar
@onready var _accel_label: Label = %AccelLabel
@onready var _launch_button: Button = %LaunchButton

var _selected: MechData
## MountPointData.id -> WeaponData / ArmorData
var _weapon_picks: Dictionary = {}
var _armor_picks: Dictionary = {}


func _ready() -> void:
	for entry in ContentDB.chassis:
		_chassis_list.add_item(entry.display_name)
	_chassis_list.item_selected.connect(_on_chassis_selected)
	_launch_button.pressed.connect(_on_launch_pressed)
	if not ContentDB.chassis.is_empty():
		_chassis_list.select(0)
		_on_chassis_selected(0)
	if "--autotest" in OS.get_cmdline_user_args():
		_run_autotest.call_deferred()


func _on_chassis_selected(index: int) -> void:
	_selected = ContentDB.chassis[index]
	_weapon_picks.clear()
	_armor_picks.clear()
	_chassis_info.text = "%s\n\nSpeed: %.0f   Turn: %.1f rad/s\nDry weight: %.0f   Capacity: %.0f\nPower: %.0f (+%.0f/s)\nHit locations: %d" % [
		_selected.description,
		_selected.move_speed,
		_selected.turn_speed,
		_selected.base_weight,
		_selected.carry_capacity,
		_selected.power_capacity,
		_selected.power_regen,
		_selected.hit_locations.size(),
	]
	_rebuild_mount_rows()
	_refresh_summary()


func _rebuild_mount_rows() -> void:
	for child in _weapon_mounts_box.get_children():
		child.queue_free()
	for child in _armor_mounts_box.get_children():
		child.queue_free()
	for mount in _selected.weapon_mounts:
		_add_mount_row(_weapon_mounts_box, mount, ContentDB.weapons, _weapon_picks)
	for mount in _selected.armor_mounts:
		_add_mount_row(_armor_mounts_box, mount, ContentDB.armor, _armor_picks)


func _add_mount_row(container: VBoxContainer, mount: MountPointData, catalog: Array, picks: Dictionary) -> void:
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = "%s  (max %s)" % [mount.display_name, Types.bulk_name(mount.max_bulk)]
	label.custom_minimum_size = Vector2(240, 0)
	row.add_child(label)

	var options := OptionButton.new()
	options.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	options.add_item("— Empty —")
	options.set_item_metadata(0, null)
	for item in catalog:
		if mount.accepts(item.bulk):
			options.add_item("%s  (%s, %.0f wt)" % [item.display_name, Types.bulk_name(item.bulk), item.weight])
			options.set_item_metadata(options.item_count - 1, item)
	options.item_selected.connect(_on_mount_item_selected.bind(options, mount.id, picks))
	row.add_child(options)
	container.add_child(row)


func _on_mount_item_selected(index: int, options: OptionButton, mount_id: StringName, picks: Dictionary) -> void:
	var item = options.get_item_metadata(index)
	if item == null:
		picks.erase(mount_id)
	else:
		picks[mount_id] = item
	_refresh_summary()


func _loadout_weight() -> float:
	var total := 0.0
	for item in _weapon_picks.values():
		total += item.weight
	for item in _armor_picks.values():
		total += item.weight
	return total


func _refresh_summary() -> void:
	if _selected == null:
		return
	var weight := _loadout_weight()
	var over := weight > _selected.carry_capacity
	_weight_label.text = "Carry weight: %.0f / %.0f%s" % [
		weight, _selected.carry_capacity, "   OVERWEIGHT" if over else ""]
	_weight_label.add_theme_color_override(&"font_color",
		Color(0.92, 0.35, 0.35) if over else Color(0.85, 0.87, 0.9))
	_weight_bar.max_value = _selected.carry_capacity
	_weight_bar.value = minf(weight, _selected.carry_capacity)
	var responsiveness := 100.0 * _selected.base_weight / maxf(_selected.base_weight + weight, 1.0)
	_accel_label.text = "Responsiveness: %d%%" % roundi(responsiveness)
	_launch_button.disabled = over


func _on_launch_pressed() -> void:
	GameState.chassis = _selected
	GameState.weapon_loadout = _weapon_picks.duplicate()
	GameState.armor_loadout = _armor_picks.duplicate()
	get_tree().change_scene_to_file(MISSION_SCENE)


## Dev smoke test: `godot --headless --quit-after 30 -- --autotest`
## equips the last (biggest) option in every mount and launches.
func _run_autotest() -> void:
	for box in [_weapon_mounts_box, _armor_mounts_box]:
		for row in box.get_children():
			for child in row.get_children():
				if child is OptionButton and child.item_count > 1:
					child.select(child.item_count - 1)
					child.item_selected.emit(child.item_count - 1)
	print("Autotest: %s | launch disabled: %s" % [_weight_label.text, _launch_button.disabled])
	if not _launch_button.disabled:
		_on_launch_pressed()
