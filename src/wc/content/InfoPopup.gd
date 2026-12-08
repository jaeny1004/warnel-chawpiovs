#
# InfoPopup: a modal panel (title, scrollable body, footer buttons). Esc or
# Close closes it (not while a card is zoomed); the screen below gets its
# keyboard focus back. Freed when closed.
#
extends Control

signal closed

var panel := PanelContainer.new()
var body := VBoxContainer.new()
var header := HBoxContainer.new()
var title_label := Label.new()
var footer := HBoxContainer.new()
var close_button := Button.new()
var scroll := ScrollContainer.new()
var _focus_before = null
var _disabled_focus := {}

func setup(size := Vector2(1400, 880)):
	name = "InfoPopup"
	anchor_right = 1.0
	anchor_bottom = 1.0
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim = ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.anchor_right = 1.0
	dim.anchor_bottom = 1.0
	add_child(dim)
	for a in ["anchor_left", "anchor_right", "anchor_top", "anchor_bottom"]:
		panel.set(a, 0.5)
	panel.margin_left = -size.x / 2
	panel.margin_right = size.x / 2
	panel.margin_top = -size.y / 2
	panel.margin_bottom = size.y / 2
	var s = StyleBoxFlat.new()
	s.bg_color = Color("19263d")
	s.border_color = Color("fff4d9")
	s.set_border_width_all(3)
	s.content_margin_left = 24
	s.content_margin_right = 24
	s.content_margin_top = 16
	s.content_margin_bottom = 16
	panel.add_stylebox_override("panel", s)
	add_child(panel)
	var v = VBoxContainer.new()
	v.add_constant_override("separation", 10)
	panel.add_child(v)
	title_label.add_font_override("font", cfc.get_font("res://themes/darktheme/fonts/Bangers/Bangers-Regular.ttf", 40))
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_label.clip_text = true
	header.add_child(title_label)
	v.add_child(header)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.scroll_horizontal_enabled = false
	v.add_child(scroll)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_constant_override("separation", 8)
	scroll.add_child(body)
	footer.alignment = BoxContainer.ALIGN_END
	footer.add_constant_override("separation", 16)
	v.add_child(footer)
	close_button.text = TranslationServer.translate("CONTENT_CLOSE")
	close_button.name = "CloseButton"
	close_button.add_font_override("font", cfc.get_font("res://fonts/korean/NanumGothic-Regular.ttf", 22))
	close_button.rect_min_size = Vector2(180, 44)
	close_button.connect("pressed", self, "close")
	footer.add_child(close_button)

# container_to_disable: the screen below (its buttons leave the focus order)
func open(container_to_disable = null):
	_focus_before = get_focus_owner()
	if container_to_disable:
		_disabled_focus = cfc.disable_focus_mode(container_to_disable)
	visible = true
	raise()
	close_button.grab_focus()

func add_footer_button(text: String, target: Object, method: String, binds := []) -> Button:
	var b = Button.new()
	b.text = text
	b.add_font_override("font", cfc.get_font("res://fonts/korean/NanumGothic-Regular.ttf", 22))
	b.rect_min_size = Vector2(200, 44)
	b.connect("pressed", target, method, binds)
	footer.add_child(b)
	footer.move_child(close_button, footer.get_child_count() - 1)
	return b

func _unhandled_input(event):
	if visible and event.is_action_pressed("ui_cancel"):
		var z = get_tree().current_scene.get_node_or_null("CardZoom")
		if z and z.visible:
			return
		get_tree().set_input_as_handled()
		close()

func close():
	if !visible:
		return
	visible = false
	if _disabled_focus:
		cfc.enable_focus_mode(_disabled_focus)
		_disabled_focus = {}
	if _focus_before and is_instance_valid(_focus_before) and _focus_before.is_visible_in_tree():
		_focus_before.grab_focus()
	emit_signal("closed")
	queue_free()
