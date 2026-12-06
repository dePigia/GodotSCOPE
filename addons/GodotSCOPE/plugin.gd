@tool
extends EditorPlugin

## Plugin base code.


const AUTOLOAD_NAME: String = "GodotSCOPE"
const AUTOLOAD_SCRIPT: String = "res://addons/GodotSCOPE/runtime/autoload.gd"
const TOOL_PANEL: PackedScene = preload("res://addons/GodotSCOPE/editor/panel/tool_panel.tscn")
const BRIDGE: Script = preload("res://addons/GodotSCOPE/editor/debugger_bridge.gd")


var _panel_instance: Control
var _debugger_bridge: EditorDebuggerPlugin


## Add the autoload script when the plugin is enabled.
func _enable_plugin() -> void:
	add_autoload_singleton(AUTOLOAD_NAME, AUTOLOAD_SCRIPT)


## Remove the autoload script when the plugin is enabled.
func _disable_plugin() -> void:
	remove_autoload_singleton(AUTOLOAD_NAME)


## Called when entering scene tree.
func _enter_tree() -> void:
	_panel_instance = TOOL_PANEL.instantiate()
	EditorInterface.get_editor_main_screen().add_child(_panel_instance)
	_make_visible(false)

	_debugger_bridge = BRIDGE.new(_panel_instance)
	add_debugger_plugin(_debugger_bridge)


## Called when exiting scene tree.
func _exit_tree() -> void:
	if _debugger_bridge:
		remove_debugger_plugin(_debugger_bridge)
		_debugger_bridge = null
	if _panel_instance:
		_panel_instance.queue_free()
		_panel_instance = null


## Make the plugin panel in the main screen.
func _has_main_screen() -> bool:
	return true


## Change the visible of the panel.
func _make_visible(visible: bool) -> void:
	if _panel_instance:
		_panel_instance.visible = visible


## Returns the name displayed on the main screen.
func _get_plugin_name() -> String:
	return "GodotSCOPE"


## Returns the icon displayed on the main screen.
func _get_plugin_icon() -> Texture2D:
	return preload("res://addons/GodotSCOPE/icon/GodotSCOPE-logo-white-3.svg")
