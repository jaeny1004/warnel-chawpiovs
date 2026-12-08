#
# CardThumb: a card picture button; pressed (click / Enter): CardZoom.
#
extends TextureButton

const Catalog = preload("res://src/wc/content/ContentCatalog.gd")
const CardZoom = preload("res://src/wc/content/CardZoom.gd")

var card_id := ""

func setup(id: String, size: Vector2, keep_texture: bool = true):
	card_id = id
	expand = true
	stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	rect_min_size = size
	texture_normal = Catalog.card_texture(id, keep_texture)
	hint_tooltip = str(WCUtils.get_translated_property(id, "Name"))
	focus_mode = Control.FOCUS_ALL
	if !texture_normal:
		var l = Label.new()
		l.text = hint_tooltip
		l.autowrap = true
		l.align = Label.ALIGN_CENTER
		l.valign = Label.VALIGN_CENTER
		l.anchor_right = 1.0
		l.anchor_bottom = 1.0
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(l)

func _pressed():
	CardZoom.open(self, card_id)

func _draw():
	if has_focus():
		draw_rect(Rect2(Vector2.ZERO, rect_size), Color("ffd54d"), false, 3.0)
