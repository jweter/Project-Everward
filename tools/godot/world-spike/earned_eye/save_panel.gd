extends VBoxContainer
## Saves tab: name and save the current game, or load or delete any earlier one.
const SaveLibrary = preload("res://earned_eye/save_library.gd")
const SaveCards = preload("res://earned_eye/save_cards.gd")

var host: Node
var library := SaveLibrary.new()
var name_edit: LineEdit
var save_button: Button
var list: ItemList
var load_button: Button
var delete_button: Button
var status: Label
var dialog: ConfirmationDialog
var items: Array[Dictionary] = []
var cards: SaveCards
var message := ""
## Confirmed action: "load" or "delete", for the save at pending_path.
var pending := ""
var pending_path := ""

func mount(eye: Node) -> void:
	host = eye
	library.host = eye
	var heading := Label.new()
	heading.theme_type_variation = "HeadingLabel"
	heading.text = "Save games"
	add_child(heading)
	var name_row := HBoxContainer.new()
	add_child(name_row)
	var name_label := Label.new()
	name_label.text = "Save name:"
	name_row.add_child(name_label)
	name_edit = LineEdit.new()
	name_edit.max_length = SaveLibrary.NAME_MAX
	name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_edit.text_submitted.connect(func(_text: String): save_game())
	name_row.add_child(name_edit)
	save_button = Button.new()
	save_button.theme_type_variation = "PrimaryButton"
	save_button.text = "Save game"
	save_button.pressed.connect(save_game)
	name_row.add_child(save_button)
	status = Label.new()
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(status)
	list = ItemList.new()
	list.custom_minimum_size.y = 170
	list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list.item_selected.connect(func(_index: int): refresh())
	list.item_activated.connect(func(_index: int): ask("load"))
	add_child(list)
	cards = SaveCards.new()
	cards.mount(list, func() -> Array: return items)
	var row := HBoxContainer.new()
	add_child(row)
	load_button = Button.new()
	load_button.text = "Load selected save"
	load_button.pressed.connect(ask.bind("load"))
	row.add_child(load_button)
	delete_button = Button.new()
	delete_button.text = "Delete selected save"
	delete_button.pressed.connect(ask.bind("delete"))
	row.add_child(delete_button)
	dialog = ConfirmationDialog.new()
	dialog.confirmed.connect(commit)
	dialog.canceled.connect(func(): pending = "")
	add_child(dialog)

## Re-reads the disk. Called when the tab opens and after a save or delete, not
## by the once-a-second refresh.
func open() -> void:
	message = ""
	reload("")

func focus_name() -> void:
	name_edit.grab_focus()
	name_edit.select_all()

func reload(select_path: String) -> void:
	items = library.entries()
	cards.pictures.clear()
	list.clear()
	for i in items.size():
		list.add_item(line(items[i]))
		if items[i]["path"] == select_path:
			list.select(i)
			list.ensure_current_is_visible()
	name_edit.placeholder_text = library.default_name(items)
	refresh()

static func line(entry: Dictionary) -> String:
	var text := "%s   |   %s" % [entry["name"], SaveLibrary.stamp(entry["unix"])]
	if not entry["readable"]:
		return text + "   |   damaged, cannot be loaded"
	if entry["played_s"] >= 0.0:
		var minutes := int(entry["played_s"] / 60.0)
		text += "   |   mission time %d h %02d min" % [minutes / 60, minutes % 60]
	if entry["reserve"] >= 0.0:
		text += "   |   battery %.0f%%" % (100.0 * entry["reserve"])
	return text

func selected() -> Dictionary:
	var picked := list.get_selected_items()
	return items[picked[0]] if picked.size() == 1 and picked[0] < items.size() else {}

func refresh() -> void:
	if status == null:
		return
	var save_blocker: String = host.opening_checkpoint_blocker()
	save_button.disabled = not save_blocker.is_empty()
	save_button.tooltip_text = save_blocker
	var entry := selected()
	load_button.disabled = entry.is_empty() or not entry["readable"] or not host.opening_available()
	delete_button.disabled = entry.is_empty()
	var lines: PackedStringArray = []
	if not message.is_empty():
		lines.append(message)
	if not save_blocker.is_empty():
		lines.append("Saving is paused: " + save_blocker)
	if items.is_empty():
		lines.append("No saves yet. Type a name and select Save game.")
	elif message.is_empty() and save_blocker.is_empty():
		lines.append("%d saves. Each is kept separately with its date and time, and there is no limit. Select one to load it." % items.size())
	status.text = "\n".join(lines)

func save_game() -> void:
	var blocker: String = host.opening_checkpoint_blocker()
	var path := "" if not blocker.is_empty() else library.save(name_edit.text)
	if path.is_empty():
		message = "Not saved. Your other saves are unchanged."
		refresh()
		return
	name_edit.clear()
	reload(path)
	message = "Saved \"%s\"." % selected().get("name", "")
	refresh()

func ask(action_id: String) -> void:
	var entry := selected()
	if entry.is_empty() or (load_button if action_id == "load" else delete_button).disabled:
		return
	pending = action_id
	pending_path = entry["path"]
	var title := "\"%s\" (%s)" % [entry["name"], SaveLibrary.stamp(entry["unix"])]
	dialog.title = "Load game" if action_id == "load" else "Delete save"
	dialog.ok_button_text = "Load" if action_id == "load" else "Delete"
	dialog.dialog_text = "Load %s?\nAnything since your last save will be lost." % title if action_id == "load" else "Delete %s?\nThis cannot be undone." % title
	dialog.popup_centered()

func commit() -> void:
	var action_id := pending
	var path := pending_path
	pending = ""
	if action_id == "load":
		var title: String = library.describe(path, "Opening checkpoint")["name"]
		if library.load_save(path):
			message = "Loaded \"%s\"." % title
			host.terminal.recovery.message = message + " Verify systems before continuing."
			host.terminal.refresh()
		else:
			message = "\"%s\" could not be loaded. Your current game is unchanged." % title
	elif action_id == "delete":
		var removed := library.delete(path)
		reload("")
		message = "Save deleted." if removed else "The save could not be deleted."
	refresh()
