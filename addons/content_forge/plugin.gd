@tool
extends EditorPlugin

## Registers the Content Forge dock. All the actual work lives in
## content_dock.gd (UI) and content_validator.gd (logic), so the validator
## can also be run headlessly.

const DOCK_SCENE := preload("res://addons/content_forge/content_dock.tscn")

var _dock: Control


func _enter_tree() -> void:
	_dock = DOCK_SCENE.instantiate()
	add_control_to_dock(DOCK_SLOT_LEFT_UR, _dock)


func _exit_tree() -> void:
	remove_control_from_docks(_dock)
	_dock.queue_free()
