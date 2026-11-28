extends Control

## Post-mission debrief: shows win/loss and basic stats from GameState
## (populated by MissionController), then returns to the start screen.

const START_SCENE := "res://scenes/screens/start.tscn"

@onready var _result_label: Label = %ResultLabel
@onready var _stats_label: Label = %StatsLabel
@onready var _continue_button: Button = %ContinueButton


func _ready() -> void:
	if GameState.last_mission_won:
		_result_label.text = "MISSION COMPLETE"
		_result_label.add_theme_color_override(&"font_color", Color(0.55, 0.9, 0.55))
	else:
		_result_label.text = "MISSION FAILED"
		_result_label.add_theme_color_override(&"font_color", Color(0.92, 0.35, 0.35))
	var minutes := int(GameState.last_mission_duration) / 60
	var seconds := int(GameState.last_mission_duration) % 60
	_stats_label.text = "Enemies destroyed: %d / %d\nMission time: %02d:%02d" % [
		GameState.last_enemies_destroyed, GameState.last_enemies_total, minutes, seconds]
	_continue_button.pressed.connect(_on_continue_pressed)
	if "--autotest" in OS.get_cmdline_user_args():
		print("[autotest] debrief: %s | %s" % [_result_label.text, _stats_label.text.replace("\n", " | ")])


func _on_continue_pressed() -> void:
	get_tree().change_scene_to_file(START_SCENE)
