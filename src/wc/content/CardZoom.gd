#
# CardZoom: a card shown large over the screen. Click / Esc / Enter closes;
# the keyboard focus goes back where it was. One per scene: CardZoom.open().
#
extends Control

const Catalog = preload("res://src/wc/content/ContentCatalog.gd")

var picture := TextureRect.new()
var caption := Label.new()
var card_id := ""
var _restore_focus = null

static func open(from: Node, id: String) -> void:
	if !id or !from or !from.is_inside_tree():
		return
	var root = from.get_tree().current_scene
	var z = root.get_node_or_null("CardZoom")
	if !z:
		z = load("res://src/wc/content/CardZoom.gd").new()
		root.add_child(z)
	z.show_card(id)

func _init():
	name = "CardZoom"
	anchor_right = 1.0
	anchor_bottom = 1.0
	mouse_filter = Control.MOUSE_FILTER_STOP
	pause_mode = Node.PAUSE_MODE_PROCESS
	visible = false
	var dim = ColorRect.new()
	dim.color = Color(0, 0, 0, 0.72)
	dim.anchor_right = 1.0
	dim.anchor_bottom = 1.0
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	picture.expand = true
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	for a in ["anchor_left", "anchor_right", "anchor_top", "anchor_bottom"]:
		picture.set(a, 0.5)
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(picture)
	caption.align = Label.ALIGN_CENTER
	caption.valign = Label.VALIGN_CENTER
	caption.anchor_right = 1.0
	caption.anchor_top = 0.5
	caption.anchor_bottom = 0.5
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(caption)

func show_card(id: String):
	card_id = id
	var tex = Catalog.card_texture(id, false)
	picture.texture = tex
	var card = cfc.get_card_by_id(id)
	var horizontal = card and card.get("_horizontal", false)
	var size = Vector2(840, 600) if horizontal else Vector2(560, 784)
	picture.margin_left = -size.x / 2
	picture.margin_right = size.x / 2
	picture.margin_top = -size.y / 2
	picture.margin_bottom = size.y / 2
	caption.text = ""
	if !tex:
		caption.text = str(WCUtils.get_translated_property(id, "Name")) + "\n(" + TranslationServer.translate("no picture") + ")"
	_restore_focus = get_focus_owner()
	visible = true
	raise()

func _gui_input(event):
	if event is InputEventMouseButton and event.pressed:
		accept_event()
		close()

func _unhandled_input(event):
	if visible and (event.is_action_pressed("ui_cancel") or event.is_action_pressed("ui_accept")):
		get_tree().set_input_as_handled()
		close()

func close():
	visible = false
	picture.texture = null
	if _restore_focus and is_instance_valid(_restore_focus) and _restore_focus.is_visible_in_tree():
		_restore_focus.grab_focus()
