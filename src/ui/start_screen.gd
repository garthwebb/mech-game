extends Control

## Start screen: new mission / continue / settings / credits. Continue,
## settings, and credits are stubbed per phase-1 scope — no save system or
## options/story content exists yet.

const LOADOUT_SCENE := "res://scenes/screens/loadout.tscn"

@onready var _new_mission_button: Button = %NewMissionButton
@onready var _continue_button: Button = %ContinueButton
@onready var _settings_button: Button = %SettingsButton
@onready var _credits_button: Button = %CreditsButton


func _ready() -> void:
	_new_mission_button.pressed.connect(_on_new_mission_pressed)
	# Stubbed: no save/continue, settings, or credits content yet.
	_continue_button.disabled = true
	_settings_button.disabled = true
	_credits_button.disabled = true
	if "--autotest" in OS.get_cmdline_user_args():
		_on_new_mission_pressed.call_deferred()


func _on_new_mission_pressed() -> void:
	get_tree().change_scene_to_file(LOADOUT_SCENE)
