@tool
extends Tree

## This script is used to view and manage the tree of monitored properties.


## Signal that is emitted when a property is enabled or disabled.
signal watch_toggled(index: int, enabled: bool)

## Signal that is emitted when a property is removed.
signal watch_removed(index: int)


const PROTOCOL: Script = preload("res://addons/GodotSCOPE/protocol.gd")

const COL_NAME: int = 0
const COL_VALUE: int = 1
const COL_REMOVE: int = 2


var _rows: Dictionary = {}


func _ready() -> void:
    ## Sets the three columns, hide the root, select the entire row, show headers, make only the first column expandable.
    columns = 3
    hide_root = true
    select_mode = Tree.SELECT_ROW
    column_titles_visible = true
    set_column_title(COL_NAME, "Property")
    set_column_title(COL_VALUE, "Value")

    set_column_expand(COL_NAME, true)
    set_column_expand(COL_VALUE, false)
    set_column_custom_minimum_width(COL_VALUE, 90)
    set_column_expand(COL_REMOVE, false)
    set_column_custom_minimum_width(COL_REMOVE, 32)

    ## Connect the item_edited signal to the _on_item_edited() function.
    item_edited.connect(_on_item_edited)

    ## Connect the button_clicked signal to the _on_button_clicked() function.
    button_clicked.connect(_on_button_pressed)


## Recrate the tree from zero.
## Create the root, include the node type icon, the checkbox, the name, the trash can and a color square.
## Then the watch index is saved in the metadata for that row.
func set_watches(watches: Array) -> void:
    clear()
    _rows.clear()

    var root: TreeItem = create_item()
    var groups: Dictionary = {}

    for i in watches.size():
        var w: Dictionary = watches[i]

        var group: TreeItem = groups.get(w.path)
        if group == null:
            group = create_item(root)
            group.set_text(COL_NAME, _node_label(w.path))

            var icon: Texture2D = _icon_for(w.get("class", "Node"))
            if icon:
                group.set_icon(COL_NAME, icon)

            group.set_selectable(COL_NAME, false)
            group.set_selectable(COL_VALUE, false)
            group.set_selectable(COL_REMOVE, false)
            groups[w.path] = group

        var item: TreeItem = create_item(group)

        item.set_cell_mode(COL_NAME, TreeItem.CELL_MODE_CHECK)
        item.set_editable(COL_NAME, true)
        item.set_checked(COL_NAME, w.get("enabled", true))
        item.set_text(COL_NAME, w.prop)
        item.set_icon(COL_NAME, _swatch(PROTOCOL.COLORS[i % PROTOCOL.COLORS.size()]))
        item.set_tooltip_text(COL_NAME, "%s : %s" % [w.path, w.prop])

        item.set_text(COL_VALUE, "-")
        item.set_text_alignment(COL_VALUE, HORIZONTAL_ALIGNMENT_RIGHT)

        if has_theme_icon("Remove", "EditorIcons"):
            item.add_button(COL_REMOVE, get_theme_icon("Remove", "EditorIcons"), 0, false, "Rimuovi")

        item.set_metadata(COL_NAME, i)
        _rows[i] = item


## Set the text in the “Value” column of that row.
func set_value(index: int, text: String) -> void:
    var item: TreeItem = _rows.get(index)

    if item:
        item.set_text(COL_VALUE, text)


## Function called everytime the property checkbox is changed.
## Calls the _emit_edit() function, passing the property and the column.
func _on_item_edited() -> void:
    _emit_edit(get_edited(), get_edited_column())


## Called from the _on_item_edited() function.
## Emits the watch_toggled signal, passing the metadata and the checked value.
func _emit_edit(item: TreeItem, column: int) -> void:
    if item != null and column == COL_NAME:
        watch_toggled.emit(int(item.get_metadata(COL_NAME)), item.is_checked(COL_NAME))


## Function called from the button_clicked signal.
## If the property exists, emit the watch_removed signal, for remove the propery on the watch.
func _on_button_pressed(item: TreeItem, column: int, _id: int, _mouse_button: int) -> void:
    if column == COL_REMOVE:
        watch_removed.emit(int(item.get_metadata(COL_NAME)))


## Function that returns the name node.
## If the node is a root of the scene, returns "(root of the scene)", else return the name of the node.
func _node_label(path: String) -> String:
    return "(root of the scene)" if path == "." else path


## Function that returns the image of the node.
## Checks if there is the node icon, else return the icon of the father's node.
func _icon_for(node_class: String) -> Texture2D:
    var current: String = node_class

    while current != "":
        if has_theme_icon(current, "EditorIcons"):
            return get_theme_icon(current, "EditorIcons")
        current = ClassDB.get_parent_class(current)

    return null


## Function that a colored square image.
## The colored square used is the same of the colored graph.
func _swatch(color: Color) -> Texture2D:
    var image: Image = Image.create(12, 12, false, Image.FORMAT_RGBA8)
    image.fill(color)

    return ImageTexture.create_from_image(image)