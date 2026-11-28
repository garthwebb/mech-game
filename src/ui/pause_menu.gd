extends CanvasLayer

## Mission pause overlay (Esc). Without this there is no way out of a
## mission short of winning or dying.
##
## Runs with process_mode ALWAYS so it still receives input while the tree
## is paused; everything else in the mission uses the default INHERIT and so
## freezes. Aborting reports the mission as failed through the normal
## mission-end path rather than jumping straight to a scene, so the debrief
## sees consistent stats.

signal abort_requested

@onready var _resume_button: Button = %ResumeButton
@onready var _abort_button: Button = %AbortButton


func _ready() -> void:
	hide()
	_resume_button.pressed.connect(_on_resume_pressed)
	_abort_button.pressed.connect(_on_abort_pressed)


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed(&"ui_cancel"):
		return
	get_viewport().set_input_as_handled()
	if visible:
		_on_resume_pressed()
	else:
		open()


func open() -> void:
	show()
	get_tree().paused = true
	_resume_button.grab_focus()


func close() -> void:
	hide()
	get_tree().paused = false


func _on_resume_pressed() -> void:
	close()


func _on_abort_pressed() -> void:
	# Unpause before handing off: the paused flag is global and would
	# otherwise carry into the debrief screen and freeze it.
	close()
	abort_requested.emit()
