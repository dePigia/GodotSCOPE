@tool
extends PanelContainer

## This is the script for the plugin's main panel.
## Everything that happens is viewed or modified from this panel.


## Signal that is emitted when the config is changed.
signal config_changed


const HISTORY_STORE: Script = preload("res://addons/GodotSCOPE/editor/history_store.gd")
const ALARM_DIALOG: PackedScene = preload("res://addons/GodotSCOPE/editor/alarm/alarm_dialog.tscn")

const PROPERTY_TYPES: PackedInt32Array = [TYPE_INT, TYPE_FLOAT, TYPE_BOOL, TYPE_VECTOR2, TYPE_VECTOR3, TYPE_COLOR]
const SETTING_SECTION: String = "debugger_plugin"
const SETTING_SPLIT: String = "split_offset"


var watches: Array[Dictionary] = []
var rules: Array[Dictionary] = []
var store: HISTORY_STORE = HISTORY_STORE.new()


var _check_every_n: int = 2
var _picked_path: String = ""
var _picked_class: String = "Node"

var _running: bool = false
var _paused: bool = false
var _live: bool = true
var _cursor_index: int = -1

var _alarm_dialog: ConfirmationDialog


@onready var history_label: Label = $VBoxContainer/HBoxContainer2/HistoryLabel
@onready var history_button: Button = $VBoxContainer/HBoxContainer2/HistoryButton
@onready var add_property_button: Button = $VBoxContainer/HSplitContainer/VBoxContainer/HBoxContainer/AddPropertyButton
@onready var add_alarm_button: Button = $VBoxContainer/HSplitContainer/VBoxContainer/HBoxContainer/AddAlarmButton
@onready var tree: Tree = $VBoxContainer/HSplitContainer/VBoxContainer/PropertyTree
@onready var split: HSplitContainer = $VBoxContainer/HSplitContainer
@onready var graph: VBoxContainer = $VBoxContainer/HSplitContainer/GraphArea


func _ready() -> void:
	add_property_button.text = "Add Property"
	add_alarm_button.text = "Add Alarm"
	history_button.text = "Back To Live"
	_update_label()

	## Connect the button to add a property to the _pick_node() function.
	add_property_button.pressed.connect(_pick_node)

	## Connect the button to add an alarm to the _on_add_alarm_button_pressed() function.
	add_alarm_button.pressed.connect(_on_add_alarm_button_pressed)

	## Connect the change_hystory button to the _go_live() function.
	history_button.pressed.connect(_go_live)

	## Connect the watch_toggled signal to the _on_watch_toggled() function.
	tree.watch_toggled.connect(_on_watch_toggled)

	## Connect the watch_removed signal to the _on_watch_removed() function.
	tree.watch_removed.connect(_on_watch_removed)

	## Connect the cursor_changed signal to the _on_cursor_changed() function.
	graph.cursor_changed.connect(_on_cursor_changed)

	## Changes the split offset of the HSplitContainer based on the previously saved value.
	var settings: EditorSettings = EditorInterface.get_editor_settings()
	split.split_offset = int(settings.get_project_metadata(SETTING_SECTION, SETTING_SPLIT, 0))

	## Connect the drag_ended signal to the _on_split_drag_ended() function.
	split.drag_ended.connect(_on_split_drag_ended)


## Called when debugging is started from godot.
func begin_run() -> void:
	_running = true
	_paused = false
	_live = true

	_rebuild_graph()
	_refresh_tree.call_deferred()
	_update_label()


## Called when debugging is stopped from godot.
func end_run() -> void:
	_running = false

	_update_label()


## Called when debugging is paused from an alarm.
func on_paused() -> void:
	_paused = true
	_live = false

	var last: int = store.count() - 1
	if last >= 0:
		_cursor_index = last
		graph.show_cursor_at(last)

		_update_tree_values()

	_update_label()


## Called when debugging is continued from godot.
func on_continued() -> void:
	_paused = false

	_go_live()


## Returns the current configuration to be monitored.
## Consists of an array containing the sampling frequency, an array of paths and properties, and an array of rules.
func build_config() -> Array:
	var w: Array = []
	for i in watches:
		w.append([i.path, i.prop])

	var r: Array = []
	for i in rules.size():
		r.append([i, rules[i].series, rules[i].op, rules[i].value, rules[i].action])

	return [_check_every_n, w, r]


## Adds a rule to the configuration and emit the config changed signal.
func add_rule(series: int, op: String, value: float, action: String = "pause") -> void:
	rules.append({"series": series, "op": op, "value": value, "action": action})

	config_changed.emit()


## Add new samples in the store batch, and then redraw the graphs and update the tree values.
func add_batch(start_frame: int, step: int, n_series: int, flat: PackedFloat32Array) -> void:
	store.append_batch(start_frame, step, n_series, flat)
	graph.refresh()

	_update_tree_values()


## When an alarm goes off in the game, save the grame in the store and refresh the graph.
func add_alarm(_rule_id: int, frame: int) -> void:
	store.alarms.append(frame)

	graph.refresh()


## Remove all the rules and emit the config changed signal.
func clear_rules() -> void:
	rules.clear()

	config_changed.emit()


## Opens the godot node selector in the scene currently open in the editor.
## When the node is selected, it calls the _on_node_picked() function, passing the path of the selected node.
func _pick_node() -> void:
	EditorInterface.popup_node_selector(_on_node_picked)


## Saves the node, the class and the path on some variables.
## Opens the godot property selector based on the node, allowing you to choose from the available properties.
## Then calls the _on_prop_picked() function, passing the property selected.
func _on_node_picked(path) -> void:
	var node_path: NodePath = NodePath(path)
	if node_path.is_empty():
		return

	var root := EditorInterface.get_edited_scene_root()
	if root == null:
		return

	var node := root.get_node_or_null(node_path)
	if node == null:
		return

	_picked_path = str(root.get_path_to(node))
	_picked_class = node.get_class()

	EditorInterface.popup_property_selector(node, _on_prop_picked, PROPERTY_TYPES)


## Take the property picked, remove the ":" prefix and reuturns the result of _split_components() function.
## Then check if in the prop is in the watch, if not then will add it and calls _on_watches_changed() function.
func _on_prop_picked(prop) -> void:
	var prop_path: String = str(NodePath(prop)).trim_prefix(":")
	if prop_path.is_empty():
		return

	var root: Node = EditorInterface.get_edited_scene_root()
	var node: Node = root.get_node_or_null(_picked_path) if root else null

	var added: bool = false

	for i in _split_components(node, prop_path):
		if _has_swatch(_picked_path, i):
			continue

		watches.append({"path": _picked_path, "prop": i, "class": _picked_class, "enabled": true})
		added = true

	if added:
		_on_watches_changed()


## Called in the for of the _on_prop_picked() function.
## Take the propery picked, and if the property is a Vector2, Vector3, or a Color, it breaks it down into individual properties.
## It then returns an array containing the property or the separate properties.
func _split_components(node: Node, prop_path: String) -> Array[String]:
	if node == null:
		return [prop_path]

	match typeof(node.get_indexed(prop_path)):
		TYPE_VECTOR2:
			return [prop_path + ":x", prop_path + ":y"]
		TYPE_VECTOR3:
			return [prop_path + ":x", prop_path + ":y", prop_path + ":z"]
		TYPE_COLOR:
			return [prop_path + ":r", prop_path + ":g", prop_path + ":b", prop_path + ":a"]

	return [prop_path]


## Function that checks if in the watch theres already the property.
func _has_swatch(path: String, prop: String) -> bool:
	for i in watches:
		if i.path == path and i.prop == prop:
			return true

	return false


## Calls all the functions to change the graphs and the tree, then emit the config_changed signal.
func _on_watches_changed() -> void:
	_rebuild_graph()
	_refresh_tree.call_deferred()

	config_changed.emit()


## Change the enabled status of the property watched, and change if the is visible or not.
func _on_watch_toggled(index: int, enabled: bool) -> void:
	if index < 0 or index >= watches.size():
		return

	watches[index]["enabled"] = enabled
	graph.set_lane_visible(index, enabled)

## Removes the property on the watch, than changes the rules and calls the _on_watches_changed() function.
func _on_watch_removed(index: int) -> void:
	if index < 0 or index >= watches.size():
		return

	watches.remove_at(index)

	var kept: Array[Dictionary] = []
	for i in rules:
		if i.series == index:
			continue
		if i.series > index:
			i.series -= 1

		kept.append(i)

	rules = kept
	_on_watches_changed()


## Recreate the tree screen and change their values.
func _refresh_tree() -> void:
	tree.set_watches(watches)

	_update_tree_values()


## Changes every value of the tree rows in base of the cursor position or the last one if is 'live'.
func _update_tree_values() -> void:
	var count: int = store.count()
	if count == 0:
		return

	var index: int = count - 1 if _cursor_index < 0 else mini(_cursor_index, count - 1)
	for i in mini(watches.size(), store.series.size()):
		var value: float = store.series[i][index]
		tree.set_value(i, "-" if is_nan(value) else str(snappedf(value, 0.01)))


## Saves the position of of the HSplitContainer.
func _on_split_drag_ended() -> void:
	EditorInterface.get_editor_settings().set_project_metadata(SETTING_SECTION, SETTING_SPLIT, split.split_offset)


## Reset the store, returns the cursor to 'live' position, recreate the lanes and reapplies visibility based on the "enabled" setting.
func _rebuild_graph() -> void:
	store.reset(watches.size())
	_cursor_index = -1

	var names: Array = watches.map(func(w): return "%s.%s" % [w.path, w.prop])
	graph.set_watches(store, names)

	for i in watches.size():
		graph.set_lane_visible(i, watches[i].get("enabled", true))


## Returns the graph to 'live' position.
func _go_live() -> void:
	graph.go_live()


## Change the position of the cursro when is moved.
## Then calls the _update_tree_values() and _update_label() functions.
func _on_cursor_changed(index: int) -> void:
	_cursor_index = index
	_live = index < 0

	_update_tree_values()
	_update_label()


## Changes the hystory_label text and visible based on the plugin’s status.
func _update_label() -> void:
	if not _running:
		history_label.text = "STOPPED"
	elif _paused:
		history_label.text = "PAUSED"
	elif _live:
		history_label.text = "LIVE"
	else:
		history_label.text = "HISTORY"

	history_button.visible = not _live


## When the add_alarm button is pressed checks if the watch is empty.
## If not, opens the alarm_dialog confirmationdialog and connects the rule_confirmed signal with the function add_rule.
func _on_add_alarm_button_pressed() -> void:
	if watches.is_empty():
		EditorInterface.get_editor_toaster().push_toast("Add a property first.", EditorToaster.SEVERITY_WARNING)
		return

	if _alarm_dialog == null:
		_alarm_dialog = ALARM_DIALOG.instantiate()
		add_child(_alarm_dialog)

		_alarm_dialog.rule_confirmed.connect(add_rule)

	_alarm_dialog.open(_watch_names())


## Return the names of the propery_path e property in the watch array.
func _watch_names() -> Array:
	return watches.map(func(w) -> String: return "%s.%s" % [w.path, w.prop])
