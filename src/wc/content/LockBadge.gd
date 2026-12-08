#
# LockBadge: drawn over a content picture, never takes the mouse.
#   locked  a dark veil and a padlock (the picture stays recognizable)
#   dev     a "DEV" tag: temporarily allowed by the developer tools, not
#           unlocked
#   picked  a gold frame and a check mark: already in the team / selected
#
extends Control

var locked := false
var dev := false
var picked := false

func _init():
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	anchor_right = 1.0
	anchor_bottom = 1.0
	name = "LockBadge"

func set_state(is_locked: bool, is_dev: bool, is_picked: bool) -> void:
	locked = is_locked
	dev = is_dev
	picked = is_picked
	update()

func _draw():
	var r = Rect2(Vector2.ZERO, rect_size)
	if r.size.x < 4 or r.size.y < 4:
		return
	var s = clamp(min(r.size.x, r.size.y) * 0.3, 16.0, 56.0)
	if locked:
		draw_rect(r, Color(0.02, 0.03, 0.08, 0.6))
		var c = Vector2(r.size.x - s * 0.7, s * 0.95)
		var body = Rect2(c + Vector2(-s * 0.42, -s * 0.05), Vector2(s * 0.84, s * 0.62))
		draw_arc(c + Vector2(0, -s * 0.05), s * 0.27, PI, TAU, 16, Color("fff4d9"), max(2.0, s * 0.1), true)
		draw_rect(body.grow(2), Color("141b2a"))
		draw_rect(body, Color("ffd54d"))
		draw_circle(body.position + body.size * Vector2(0.5, 0.42), max(2.0, s * 0.08), Color("141b2a"))
	if dev:
		var font = cfc.get_font("res://fonts/korean/NanumGothic-Regular.ttf", int(clamp(s * 0.45, 11, 18)))
		var tag = Rect2(Vector2(4, 4), Vector2(font.get_string_size("DEV").x + 12, font.get_height() + 4))
		draw_rect(tag, Color("ffd54d"))
		draw_rect(tag, Color("141b2a"), false, 2.0)
		draw_string(font, tag.position + Vector2(6, font.get_ascent() + 2), "DEV", Color("141b2a"))
	if picked:
		draw_rect(r.grow(-2), Color("ffd54d"), false, 4.0)
		var c2 = Vector2(r.size.x - s * 0.55, r.size.y - s * 0.55)
		draw_circle(c2, s * 0.42, Color("141b2a"))
		draw_circle(c2, s * 0.36, Color("ffd54d"))
		var w = max(2.0, s * 0.1)
		draw_line(c2 + Vector2(-s * 0.18, 0), c2 + Vector2(-s * 0.04, s * 0.14), Color("141b2a"), w, true)
		draw_line(c2 + Vector2(-s * 0.04, s * 0.14), c2 + Vector2(s * 0.2, -s * 0.14), Color("141b2a"), w, true)
