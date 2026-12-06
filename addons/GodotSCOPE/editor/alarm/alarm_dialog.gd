@tool
extends ConfirmationDialog

## Script that opens the window to create an alarm rule.


## A signal that is emitted when the alarm is created.
## Send the position of the property in the watch, the selected control, the threshold, and the action to be performed.
signal rule_confirmed(series: int, op: String, value: float, action: String)


const PROTOCOL: Script = preload("res://addons/GodotSCOPE/protocol.gd")
const ACTIONS: Array[String] = ["mark", "pause"]


@onready var _property_option: OptionButton = $VBoxContainer/GridContainer/PropertyOption
@onready var _operator_option: OptionButton = $VBoxContainer/GridContainer/OperatorOption
@onready var _value_spin: SpinBox = $VBoxContainer/GridContainer/ValueSpin
@onready var _action_option: OptionButton = $VBoxContainer/GridContainer/ActionOption


func _ready() -> void:
    ## Connect the confirmed signal to the _on_confirmed() function.
    confirmed.connect(_on_confirmed)

    ## Fills the list of operators with the text from PROTOCOL.OPERATOR_LABELS.
    _operator_option.clear()
    for i in PROTOCOL.OPERATOR_LABELS.size():
        _operator_option.add_item(PROTOCOL.OPERATOR_LABELS[i])


## Function called by the ‘add_alarm’ button on the tool_panel.
## Fills in the list of properties and chose one preselected, or the last one.
## Then display the dialog box.
func open(names: Array, preselect: int = -1) -> void:
    _property_option.clear()

    for i in names:
        _property_option.add_item(str(i))

    if names.size() > 0:
        _property_option.select(preselect if preselect >= 0 else names.size() - 1)

    popup_centered()


## Function called when the alarm is triggered by the button and the “confirmed” signal is sent.
## If the serial port is selected, it sends the signal with all the parameters of the created alarm.
func _on_confirmed() -> void:
    var series: int = _property_option.selected
    if series < 0:
        return

    rule_confirmed.emit(series, PROTOCOL.OPERATORS[_operator_option.selected], _value_spin.value, ACTIONS[_action_option.selected])