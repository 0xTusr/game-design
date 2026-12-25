class_name NameBox
extends HBoxContainer
## Type your name, or press Random for a funny one (then a controller is enough). Stands in the
## wardrobe. `ask()` is the question for whoever comes into a lobby without a name.

const HINT: String = "Your name"
## All of them fit in Session.NAME_LENGTH.
const FUNNY: PackedStringArray = ["Captain Sock", "Sir Wobble", "Blobbert", "Zorpina", "Mister Goo", "Lady Splat", "Beep Boop", "Moon Muffin",
	"Doctor Oops", "Gloopy Joe", "Space Noodle", "Tickle Tim", "Baron Burp", "Pudding", "Zigzag Zoe", "Half a Bean", "Major Mess", "Lost Button",
	"Crumb King", "Fuzz Aldrin", "Comet Kate", "Wiggles", "Old Pickle", "Turbo Snail"]

signal entered

var field: LineEdit
## The menus take a name as soon as you are done typing. The question waits for its button.
var _at_once: bool = true


static func make(at_once: bool = true, high: float = 44.0, letters: int = 19) -> NameBox:
	var made := NameBox.new()
	made._at_once = at_once
	made.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	made.add_theme_constant_override("separation", 6)
	made.field = LineEdit.new()
	made.field.placeholder_text = HINT
	made.field.max_length = Session.NAME_LENGTH
	made.field.text = Options.nick
	made.field.alignment = HORIZONTAL_ALIGNMENT_CENTER
	made.field.custom_minimum_size = Vector2(150.0, high)
	UiKit.dress_field(made.field)
	made.field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	made.field.add_theme_font_size_override("font_size", letters)
	made.add_child(made.field)
	var dice: Button = UiKit.button("Random", made._on_random, Brand.CHOICE)
	dice.custom_minimum_size = Vector2(0.0, high)
	dice.add_theme_font_size_override("font_size", letters - 3)
	made.add_child(dice)
	return made


func _ready() -> void:
	field.text_changed.connect(_on_typed)
	field.text_submitted.connect(func(_text: String) -> void:
		_take()
		entered.emit())
	field.focus_exited.connect(_take)


## The menu closed in the middle of a word: that is what you are called.
func _exit_tree() -> void:
	_take()


## Letters we have no picture of are left out while you type.
func _on_typed(text: String) -> void:
	var fine: String = Session.usable_letters(text)
	if fine != text:
		var at: int = field.caret_column - (text.length() - fine.length())
		field.text = fine
		field.caret_column = maxi(at, 0)


func _on_random() -> void:
	field.text = another(field.text)
	_take()


static func another(than: String) -> String:
	var next: String = than
	while next == than:
		next = FUNNY[randi() % FUNNY.size()]
	return next


func _take() -> void:
	if not _at_once:
		return
	var text: String = Session.clean_name(field.text)
	if text != Options.nick:
		Net.request_name(text)


## In the middle of the lobby, once: somebody who clicked a link never saw the main menu. There is a name in the box
## already, so Enter or one press on a controller is enough.
static func ask() -> CanvasLayer:
	var layer := CanvasLayer.new()
	layer.layer = 40
	PlayerInput.menu_opened(layer)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(center)
	var panel: PanelContainer = UiKit.panel()
	center.add_child(panel)
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = 380.0
	column.add_theme_constant_override("separation", 12)
	panel.add_child(column)
	column.add_child(UiKit.label("What is your name?", 30, Brand.TITLE))
	var box: NameBox = make(false)
	box.field.text = another("")
	column.add_child(box)
	var done: Callable = func() -> void:
		var text: String = Session.clean_name(box.field.text)
		Net.request_name(text if not text.is_empty() else another(""))
		PlayerInput.menu_closed(layer)
		layer.queue_free()
	var sure: Button = UiKit.button("That's me", done, Brand.YES)
	column.add_child(sure)
	column.add_child(UiKit.label("You can change it in the wardrobe.", 15, Brand.SOFT))
	box.entered.connect(done)
	box.field.ready.connect(func() -> void:
		box.field.edit()
		box.field.select_all())
	var pads := PadHelp.new()
	pads.box = box
	pads.sure = sure
	layer.add_child(pads)
	return layer


## A controller cannot type: its first press goes from the letters to the button.
class PadHelp:
	extends Node
	var box: NameBox
	var sure: Button

	func _input(event: InputEvent) -> void:
		if event is InputEventJoypadButton and event.is_pressed() and box.field.is_editing():
			box.field.unedit()
			sure.grab_focus()
			get_viewport().set_input_as_handled()
