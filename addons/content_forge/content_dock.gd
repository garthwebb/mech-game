@tool
extends VBoxContainer

## Content Forge dock: browse every content category, create new resources
## from templates, duplicate existing ones, and run validation — all without
## leaving the editor. Selecting an item opens it in the Inspector, so the
## normal @export fields (including behavior_script slots) are the editor.

const VALIDATOR := preload("res://addons/content_forge/content_validator.gd")

@onready var _category_option: OptionButton = %CategoryOption
@onready var _item_list: ItemList = %ItemList
@onready var _new_button: Button = %NewButton
@onready var _duplicate_button: Button = %DuplicateButton
@onready var _validate_button: Button = %ValidateButton
@onready var _refresh_button: Button = %RefreshButton
@onready var _output: RichTextLabel = %Output

var _name_dialog: ConfirmationDialog
var _name_edit: LineEdit
## Set when the pending dialog is a duplicate rather than a fresh template.
var _duplicate_source: Resource


func _ready() -> void:
	for entry in ContentCatalog.CATEGORIES:
		_category_option.add_item(entry.label)
	_build_name_dialog()
	_category_option.item_selected.connect(func(_i: int) -> void: _refresh_items())
	_item_list.item_selected.connect(_on_item_selected)
	_refresh_button.pressed.connect(_refresh_items)
	_new_button.pressed.connect(_on_new_pressed)
	_duplicate_button.pressed.connect(_on_duplicate_pressed)
	_validate_button.pressed.connect(_on_validate_pressed)
	_refresh_items()


func _current_category() -> StringName:
	return ContentCatalog.CATEGORIES[_category_option.selected].id


func _refresh_items() -> void:
	_item_list.clear()
	for res in ContentCatalog.scan(_current_category()):
		var index := _item_list.add_item("%s   (%s)" % [res.get("display_name"), res.get("id")])
		_item_list.set_item_metadata(index, res.resource_path)
	_duplicate_button.disabled = true


func _on_item_selected(index: int) -> void:
	_duplicate_button.disabled = false
	var res := ResourceLoader.load(_item_list.get_item_metadata(index))
	if res != null:
		EditorInterface.edit_resource(res)


func _selected_resource() -> Resource:
	var selected := _item_list.get_selected_items()
	if selected.is_empty():
		return null
	return ResourceLoader.load(_item_list.get_item_metadata(selected[0]))


# --- creation --------------------------------------------------------------

func _build_name_dialog() -> void:
	_name_dialog = ConfirmationDialog.new()
	_name_dialog.title = "New Content"
	_name_dialog.ok_button_text = "Create"
	var box := VBoxContainer.new()
	var label := Label.new()
	label.text = "Display name (the file name and id are derived from this):"
	_name_edit = LineEdit.new()
	_name_edit.custom_minimum_size = Vector2(320, 0)
	box.add_child(label)
	box.add_child(_name_edit)
	_name_dialog.add_child(box)
	_name_dialog.register_text_enter(_name_edit)
	_name_dialog.confirmed.connect(_on_name_confirmed)
	add_child(_name_dialog)


func _on_new_pressed() -> void:
	_duplicate_source = null
	_prompt_for_name("New %s" % _current_category(), "")


func _on_duplicate_pressed() -> void:
	var res := _selected_resource()
	if res == null:
		return
	_duplicate_source = res
	_prompt_for_name("Duplicate %s" % res.get("display_name"),
		"%s Copy" % res.get("display_name"))


func _prompt_for_name(title: String, initial: String) -> void:
	_name_dialog.title = title
	_name_edit.text = initial
	_name_dialog.popup_centered()
	_name_edit.grab_focus()
	_name_edit.select_all()


func _on_name_confirmed() -> void:
	var item_name := _name_edit.text.strip_edges()
	if item_name.is_empty():
		_report_error("Name cannot be empty.")
		return
	var category := _current_category()
	var id := ContentCatalog.to_id(item_name)
	if id.is_empty():
		_report_error("'%s' has no characters usable in a file name." % item_name)
		return
	var path := ContentCatalog.folder_for(category).path_join("%s.tres" % id)
	if ResourceLoader.exists(path):
		_report_error("%s already exists." % path.get_file())
		return

	var res: Resource
	if _duplicate_source != null:
		res = _duplicate_source.duplicate(true)
		res.set("id", id)
		res.set("display_name", item_name)
	else:
		res = ContentCatalog.make_template(category, item_name)
	if res == null:
		_report_error("No template defined for category '%s'." % category)
		return

	var err := ResourceSaver.save(res, path)
	if err != OK:
		_report_error("Failed to save %s (error %d)." % [path, err])
		return
	EditorInterface.get_resource_filesystem().scan()
	_refresh_items()
	_select_by_path(path)
	EditorInterface.edit_resource(ResourceLoader.load(path))
	_output.clear()
	_output.append_text("[color=#8fdc8f]Created %s[/color]\n" % path)


func _select_by_path(path: String) -> void:
	for i in _item_list.item_count:
		if _item_list.get_item_metadata(i) == path:
			_item_list.select(i)
			_duplicate_button.disabled = false
			return


# --- validation ------------------------------------------------------------

func _on_validate_pressed() -> void:
	var issues: Array[Dictionary] = VALIDATOR.new().validate_all()
	_output.clear()
	if issues.is_empty():
		_output.append_text("[color=#8fdc8f]All content valid.[/color]")
		return
	var errors := 0
	for issue in issues:
		if issue.severity == "error":
			errors += 1
	_output.append_text("[b]%d error(s), %d warning(s)[/b]\n" % [errors, issues.size() - errors])
	for issue in issues:
		var color := "#e05a5a" if issue.severity == "error" else "#e0c05a"
		_output.append_text("[color=%s]%s[/color]  [b]%s[/b]: %s\n" % [
			color, issue.severity, issue.source, issue.message])


func _report_error(message: String) -> void:
	_output.clear()
	_output.append_text("[color=#e05a5a]%s[/color]" % message)
