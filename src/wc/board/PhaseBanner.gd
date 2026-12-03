# Compact phase banner (ROUND 2 / PLAYER PHASE): a small dark plate with
# gold text at the top center of the board, under the HUD, instead of the
# full screen phase announce.
#
# Same contract as Announce for the Announcer: "ongoing" stays true for
# "duration" seconds (the phase announce blocks the game for that time, as
# before), then the Announcer removes it. Mouse input goes through it.
#
# Created by Announcer.init_simple_announce for phase announces.
#(no class_name: loaded with preload(), keeps project.godot unchanged)
extends Control

const FADE_IN := 0.2
const FADE_OUT := 0.35
const TOP := 62.0

var ongoing := true
var delta_max := 3.0
var delta_total := 0.0
var _title := ""
var _subtitle := ""

func setup(title: String, subtitle: String, duration: float) -> void:
	_title = title
	_subtitle = subtitle
	delta_max = duration

func _ready():
	name = "PhaseBanner"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var panel = PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box = StyleBoxFlat.new()
	box.bg_color = Color(0.06, 0.08, 0.16, 0.92)
	box.border_color = Color("ffd23f")
	box.set_border_width_all(3)
	box.set_corner_radius_all(8)
	box.content_margin_left = 28
	box.content_margin_right = 28
	box.content_margin_top = 4
	box.content_margin_bottom = 6
	box.shadow_color = Color(0, 0, 0, 0.5)
	box.shadow_size = 6
	panel.add_stylebox_override("panel", box)
	add_child(panel)
	var vbox = VBoxContainer.new()
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_constant_override("separation", -4)
	panel.add_child(vbox)
	if _subtitle:
		vbox.add_child(_label(_subtitle, 22, Color("fff3b0")))
	vbox.add_child(_label(_title, 40, Color("ffd23f")))
	modulate.a = 0.0

func _label(text: String, size: int, color: Color) -> Label:
	var label = Label.new()
	label.text = text
	label.align = Label.ALIGN_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_font_override("font", cfc.get_font("res://fonts/Bangers-Regular.ttf", size))
	label.add_color_override("font_color", color)
	label.add_color_override("font_color_shadow", Color(0, 0, 0, 0.8))
	label.add_constant_override("shadow_offset_x", 2)
	label.add_constant_override("shadow_offset_y", 2)
	return label

func _process(delta):
	delta_total += delta
	if delta_total > delta_max:
		ongoing = false
		modulate.a = 0.0
		return
	var alpha = 1.0
	if delta_total < FADE_IN:
		alpha = delta_total / FADE_IN
	elif delta_max - delta_total < FADE_OUT:
		alpha = max(0.0, (delta_max - delta_total) / FADE_OUT)
	modulate.a = alpha
	var panel = get_child(0) if get_child_count() else null
	if panel:
		rect_size = panel.get_combined_minimum_size()
		panel.rect_size = rect_size
	var view_size = get_viewport().size / cfc.screen_scale
	#slides down a little while appearing
	var slide = (1.0 - min(1.0, delta_total / FADE_IN)) * 12.0
	rect_position = Vector2(view_size.x / 2 - rect_size.x / 2, TOP - slide)
