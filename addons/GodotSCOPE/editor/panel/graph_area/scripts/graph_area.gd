@tool
extends VBoxContainer

## This script does as a container for all the graphs.


## Signal that is emitted when the cursor is moved.
signal cursor_changed(index: int)


const PROTOCOL: Script = preload("res://addons/GodotSCOPE/protocol.gd")
const LANE_SCENE: PackedScene = preload("res://addons/GodotSCOPE/editor/panel/graph_area/scenes/series_lane.tscn")


var _store
var _cursor: int = -1


@onready var lanes: VBoxContainer = $MarginContainer/Lanes
@onready var overlay: Control = $MarginContainer/Overlay
@onready var time_axis: Control = $TimeAxis


func _ready() -> void:
    ## Connect the scrubbed signal to the _on_scrubbed() function.
    overlay.scrubbed.connect(_on_scrubbed)

    ## Connect the resized signal to the _layout_axis() function.
    time_axis.resized.connect(_layout_axis)

    _layout_axis()


## Function called every time the watch is changed.
## Resets all graphs, creates new ones for each property, saves the database, and refreshes the page.
func set_watches(store, names: Array) -> void:
    _store = store

    for i in lanes.get_children():
        lanes.remove_child(i)
        i.queue_free()

    for i in names.size():
        var lane: Control = LANE_SCENE.instantiate()
        lanes.add_child(lane)

        lane.setup(str(names[i]), PROTOCOL.COLORS[i % PROTOCOL.COLORS.size()], store, i)
        lane.size_flags_vertical = Control.SIZE_EXPAND_FILL

    _cursor = -1
    refresh()


## This function is responsible for drawing the lines on the graphs for each batch, and it also draws the alarms on the graphs.
func refresh() -> void:
    if _store == null:
        return

    for i in lanes.get_children():
        i.refresh()

    var count: int = _store.count()

    var ratios: PackedFloat32Array = PackedFloat32Array()
    var tips: PackedStringArray = PackedStringArray()

    if count > 1:
        for i in _store.alarms:
            var sample: int = _store.sample_of_frame(i)

            ratios.append(clampf(float(sample) / float(count - 1), 0.0, 1.0))
            tips.append("Alarm at frame %d" % i)

    overlay.set_markers(ratios, tips)

    _update_cursor(count)
    _update_axis(count)


## Function that resets the cursor to live, emits cursor_changed signal and calls refresh().
func go_live() -> void:
    _cursor = -1

    cursor_changed.emit(-1)
    refresh()


## Function that places the cursor on a specific sample and calls refresh() function.
func show_cursor_at(sample_index: int) -> void:
    _cursor = sample_index

    refresh()


## Function that shows or hides a watch's lane.
func set_lane_visible(index: int, lane_visible: bool) -> void:
    var lanes: Array[Node] = lanes.get_children()
    if index >= 0 and index < lanes.size():
        lanes[index].visible = lane_visible


## Function called by the overlay's ‘scrubbed’ signal.
## Converts the ratio to a sample index and triggers the cursor_changed event.
## Then it calls the refresh() function.
func _on_scrubbed(ratio: float) -> void:
    if _store == null:
        return

    var count: int = _store.count() if _store else 0

    if count < 2:
        return

    _cursor = int(round(ratio * (count - 1)))
    cursor_changed.emit(_cursor)

    refresh()


## Function that moves the cursor line and writes the value for the selected sample in each lane.
func _update_cursor(count: int) -> void:
    if count < 1:
        overlay.set_cursor(-1.0)

        return

    var index: int = count - 1 if _cursor < 0 else mini(_cursor, count - 1)
    overlay.set_cursor(-1.0 if _cursor < 0 else float(index) / float(maxi(count - 1, 1)))

    var lanes: Array[Node] = lanes.get_children()
    for i in mini(lanes.size(), _store.series.size()):
        lanes[i].show_value(_store.series[i][index])


## Function that calculates the total duration of the monitoring.
## Then it writes the time intervals, equally spaced from 0 to the total duration, on the five labels and repositions them.
func _update_axis(count: int) -> void:
    var ticks: float = ProjectSettings.get_setting("physics/common/physics_ticks_per_second", 60)
    var total_seconds: float = count * _store.check_every_n / ticks
    var labels: Array[Node] = time_axis.get_children()

    for i in labels.size():
        labels[i].text = "%.1f s" % (total_seconds * i / maxf(labels.size() - 1.0, 1.0))

    _layout_axis()


## Function that places each label at its exact tick mark.
func _layout_axis() -> void:
    var labels: Array[Node] = time_axis.get_children()
    var steps: float = maxf(labels.size() -1.0, 1.0)

    for i: int in labels.size():
        var label: Label = labels[i]
        var tick_x: float = time_axis.size.x * i / steps
        var width: float = label.get_minimum_size().x

        label.position = Vector2(clampf(tick_x - width * 0.5, 0.0, maxf(time_axis.size.x - width, 0.0)), 0.0)