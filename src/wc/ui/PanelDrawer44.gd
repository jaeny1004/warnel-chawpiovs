# UI 4-4: draws a panel behind a container's children (UI44.draw_panel_behind)
extends Control

var target: Control = null
var style: StyleBox = null

func _init():
	visible = false
	mouse_filter = MOUSE_FILTER_IGNORE

func draw_on_target():
	if target and style:
		target.draw_style_box(style, Rect2(Vector2(), target.rect_size))
