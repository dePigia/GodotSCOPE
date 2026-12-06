@tool
extends PanelContainer

## Script for each edge of each graph.


@onready var _swatch: ColorRect = $VBoxContainer/HBoxContainer/Swatch
@onready var _name_label: Label = $VBoxContainer/HBoxContainer/NameLabel
@onready var _value_label: Label = $VBoxContainer/HBoxContainer/ValueLabel
@onready var _plot: Control = $VBoxContainer/Plot


## Function that set up the lane.
func setup(display_name: String, color: Color, store, index: int) -> void:
    _name_label.text = display_name
    _swatch.color = color
    _plot.line_color = color
    _plot.store = store
    _plot.series_index = index
    _value_label.text = "-"
    _plot.queue_redraw()


## Function that returns the current value of the graph.
## If the value is NaN, it returns “-”, otherwise it returns a value rounded to two decimal places.
func show_value(value: float) -> void:
    _value_label.text = "-" if is_nan(value) else str(snappedf(value, 0.01))


## Function that instructs the graph to redraw itself.
func refresh() -> void:
    _plot.queue_redraw()
