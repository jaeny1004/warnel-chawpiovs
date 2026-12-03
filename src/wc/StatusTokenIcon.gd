# The picture of a status token (instead of the letter S, C or T), drawn
# over the token's coloured circle: stunned = two stars going round
# (dizzy), confused = spiral, tough = shield.
#
# Display only (Token.gd). The statuses themselves are unchanged.
#(no class_name: loaded with preload(), keeps project.godot unchanged)
extends Control

const SIZE := 58.0
const OUTLINE := Color(0, 0, 0, 1)

var status := ""

func _init(_status := ""):
	status = _status
	name = "StatusIcon"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect_min_size = Vector2(SIZE, SIZE)
	rect_size = rect_min_size

func _draw_star(center: Vector2, radius: float, color: Color) -> void:
	var points = PoolVector2Array()
	for i in 10:
		var r = radius if i % 2 == 0 else radius * 0.45
		var a = -PI / 2 + i * PI / 5
		points.append(center + Vector2(cos(a), sin(a)) * r)
	draw_colored_polygon(points, color)
	points.append(points[0])
	draw_polyline(points, OUTLINE, 3.0, true)

func _draw():
	var c = Vector2(SIZE, SIZE) / 2
	match status:
		"stunned":
			#dizzy: two stars (a big one, a small one) going round on two
			#curves of a tilted orbit. White (not the gold star of the
			#identity's own abilities), with a black outline
			var white = Color(1, 1, 1)
			#the orbit: an ellipse tilted up to the right, two arcs of it
			for arc in [[PI * 0.95, PI * 1.62], [-PI * 0.05, PI * 0.55]]:
				var points = PoolVector2Array()
				var steps = 14
				for i in steps + 1:
					var a = lerp(arc[0], arc[1], float(i) / steps)
					var p = Vector2(cos(a) * 18.0, sin(a) * 10.0).rotated(-0.32)
					points.append(c + p)
				draw_polyline(points, OUTLINE, 7.0, true)
				draw_polyline(points, white, 3.5, true)
			_draw_star(c + Vector2(-7, 7), 13.0, white)
			_draw_star(c + Vector2(12, -9), 8.0, white)
		"confused":
			#a spiral
			var points = PoolVector2Array()
			var steps = 40
			for i in steps + 1:
				var t = float(i) / steps
				var a = t * PI * 3.4
				var r = 2.0 + t * 15.0
				points.append(c + Vector2(cos(a), sin(a)) * r)
			draw_polyline(points, OUTLINE, 7.0, true)
			draw_polyline(points, Color(1, 1, 1), 3.5, true)
		"tough":
			#a shield
			var shape = [Vector2(-14, -17), Vector2(14, -17), Vector2(14, -2), Vector2(10, 8),
					Vector2(0, 18), Vector2(-10, 8), Vector2(-14, -2)]
			var points = PoolVector2Array()
			for p in shape:
				points.append(c + p)
			draw_colored_polygon(points, Color("e6edf7"))
			points.append(points[0])
			draw_polyline(points, OUTLINE, 2.5, true)
			draw_line(c + Vector2(0, -14), c + Vector2(0, 14), Color("8fa3bf"), 2.5)
