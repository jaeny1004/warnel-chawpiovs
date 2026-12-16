# UI 4-4-1: a quiet comic burst (rays and a halftone dot ring) behind a
# title, in the title's accent colour. Drawn behind its parent, takes no
# input.
extends Control

var color := Color(1, 1, 1)
var rays := 18
var dots := true

func _init():
	mouse_filter = MOUSE_FILTER_IGNORE
	show_behind_parent = true

func _draw():
	var c = rect_size / 2
	var r_out = max(rect_size.x, rect_size.y) * 0.5
	var r_in = r_out * 0.34
	#rays: thin triangles, every other one drawn
	for i in rays:
		if i % 2:
			continue
		var a0 = TAU * i / rays
		var a1 = TAU * (i + 1) / rays
		var pts = PoolVector2Array([
				c + Vector2(cos(a0), sin(a0)) * r_in * Vector2(1.6, 0.55),
				c + Vector2(cos(a0), sin(a0)) * r_out * Vector2(1.0, 0.62),
				c + Vector2(cos(a1), sin(a1)) * r_out * Vector2(1.0, 0.62),
				c + Vector2(cos(a1), sin(a1)) * r_in * Vector2(1.6, 0.55)])
		draw_colored_polygon(pts, Color(color.r, color.g, color.b, 0.10))
	if !dots:
		return
	#halftone: dots getting smaller away from the middle
	var step = 14.0
	var y = -r_out * 0.62
	while y <= r_out * 0.62:
		var x = -r_out
		while x <= r_out:
			var d = Vector2(x / r_out, y / (r_out * 0.62)).length()
			if d < 1.0 and d > 0.35:
				draw_circle(c + Vector2(x, y), 2.6 * (1.0 - d) + 0.4, Color(color.r, color.g, color.b, 0.16))
			x += step
		y += step
