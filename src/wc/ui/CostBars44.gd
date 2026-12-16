# UI 4-4: the cost distribution of a deck (costs 0..4 and 5+), small bars
# with the cost under each bar and the count above it (deck editor)
extends Control

const UI44 = preload("res://src/wc/ui/UI44.gd")

var counts := [0, 0, 0, 0, 0, 0]

func _init():
	mouse_filter = MOUSE_FILTER_IGNORE

func _draw():
	var n = counts.size()
	if !n:
		return
	var font = UI44.body_font(16)
	var top = 18.0
	var bottom = rect_size.y - 18.0
	var slot = rect_size.x / n
	var width = min(36.0, slot * 0.6)
	var most = 1
	for c in counts:
		most = max(most, int(c))
	for i in n:
		var x = slot * i + (slot - width) / 2.0
		var h = (bottom - top) * float(counts[i]) / float(most)
		draw_rect(Rect2(x, top, width, bottom - top), Color(UI44.SURFACE.r, UI44.SURFACE.g, UI44.SURFACE.b, 0.7))
		if h > 0:
			draw_rect(Rect2(x, bottom - h, width, h), UI44.GOLD)
		var label = ("5+" if i == n - 1 else str(i))
		var lw = font.get_string_size(label).x
		draw_string(font, Vector2(x + (width - lw) / 2.0, rect_size.y - 2), label, UI44.MUTED)
		var count = str(counts[i])
		var cw = font.get_string_size(count).x
		draw_string(font, Vector2(x + (width - cw) / 2.0, max(14.0, bottom - h - 4)), count, UI44.IVORY)
