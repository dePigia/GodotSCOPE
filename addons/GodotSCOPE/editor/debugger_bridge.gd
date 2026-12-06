@tool
extends EditorDebuggerPlugin

## This script sorts messages and notifications between the game and the dashboard.


const PROTOCOL: Script = preload("res://addons/GodotSCOPE/protocol.gd")


var _panel_instance: Control


## Function called when the tool_panel creates this script.
## Saves in the _panel_instance the tool_panel attributes, and connect the config_changed signal to the _send_config_to_all() function.
func _init(panel: Control) -> void:
    _panel_instance = panel
    _panel_instance.config_changed.connect(_send_config_to_all)


## Function called by godot asking what type of messages prefix the bridge accept.
func _has_capture(prefix: String) -> bool:
    return prefix == PROTOCOL.CHANNEL


## Function called by Godot every debug session.
## Connect the session signals with the tool_panel functions.
func _setup_session(session_id: int) -> void:
    var session: EditorDebuggerSession = get_session(session_id)

    session.started.connect(_panel_instance.begin_run)
    session.stopped.connect(_panel_instance.end_run)
    session.breaked.connect(func(_can_debug: bool) -> void: _panel_instance.on_paused())
    session.continued.connect(_panel_instance.on_continued)


## Function called by Godot for every messages on our channel.
## Checks if the message is correct, than call the function and returns true.
func _capture(message: String, data: Array, session_id: int) -> bool:
    match message:
        PROTOCOL.MSG_INITIALIZE:
            _send_config(session_id)
            return true
        PROTOCOL.MSG_BATCH:
            _panel_instance.add_batch(data[0], data[1], data[2], data[3])
            return true
        PROTOCOL.MSG_ALARM:
            _panel_instance.add_alarm(data[0], data[1])
            return true

    return false


## Send the configuration to a session (only if it is active).
func _send_config(session_id: int) -> void:
    var session: EditorDebuggerSession = get_session(session_id)
    if session.is_active():
        session.send_message(PROTOCOL.MSG_CONFIG, _panel_instance.build_config())


## Function called by the config_changed signal.
## To the same thing of _send_config() function, but to all the active sessions.
func _send_config_to_all() -> void:
    for i in get_sessions():
        if i.is_active():
            i.send_message(PROTOCOL.MSG_CONFIG, _panel_instance.build_config())