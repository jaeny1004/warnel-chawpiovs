# Sideways scrolling of the player's field rows (allies, upgrades and
# supports), only when a row holds more cards than fit even at their
# smallest size (BoardOrganizer "fit" grids: the cards first get smaller,
# down to the former play size): such a row shows a thin gold bar above it,
# with arrows at its ends. The mouse wheel over
# the row (or over its bar), the arrows and a click on the bar move it one
# card at a time. Nothing is shown for a row whose cards all fit.
#
# Gives way to any window (no bar, no clicks taken) while one is open.
#
# Display only: the cards stay in their slots (the game's state); only the
# grid is drawn further left, and the cards outside the row's window are
# hidden and don't take the mouse (BoardOrganizer.set_card_in_window).
#
# Created with the board's NotificationLayer. Local to this client.
#(no class_name: loaded with preload(), keeps project.godot unchanged)
extends Control

const GRID_NAMES := ["allies", "upgrade_support"]
const BAR_HEIGHT := 6.0
const ARROW_SIZE := Vector2(14, 14)
const GOLD := Color("ffd23f")

#{grid: {"window": Rect2, "count", "capacity", "offset", "max_offset"}}
var _rows := {}

func _init():
	name = "FieldScroller"
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _grids() -> Array:
	var result = []
	if !cfc.NMAP.has("board") or !is_instance_valid(cfc.NMAP.board):
		return result
	#(the field shown: another player's in multiplayer, see Board.view_hero)
	var board = cfc.NMAP.board
	var hero_id = board.get_viewed_hero_id() if board.has_method("get_viewed_hero_id") else gameData.get_current_local_hero_id()
	for name in GRID_NAMES:
		var grid = cfc.NMAP.board.get_grid(name + str(hero_id))
		if is_instance_valid(grid) and grid.has_meta("scroll_capacity"):
			result.append(grid)
	return result

func _process(_delta):
	var rows = {}
	#a window (a choice, a payment...) is above everything: the bar gives way
	#(it would be drawn over the window and take its clicks)
	var window = cfc.get_modal_menu()
	if window and window.visible:
		if !_rows.empty():
			_rows = {}
			update()
		return
	for grid in _grids():
		var count = grid.get_meta("scroll_count")
		var capacity = grid.get_meta("scroll_capacity")
		if count <= capacity or !grid.is_visible_in_tree():
			continue
		rows[grid] = {"window": grid.get_meta("scroll_window"), "count": count, "capacity": capacity,
				"offset": grid.get_meta("scroll_offset"), "max_offset": grid.get_meta("scroll_max_offset")}
	if str(rows) != str(_rows):
		_rows = rows
		update()

func scroll(grid, step: int) -> void:
	if !_rows.has(grid):
		return
	var row = _rows[grid]
	var offset = int(clamp(row["offset"] + step, 0, row["max_offset"]))
	if offset != row["offset"]:
		grid.set_meta("scroll_offset", offset)

func _bar_rect(row: Dictionary) -> Rect2:
	var w: Rect2 = row["window"]
	#in the gap above the row (under it is the hand)
	return Rect2(w.position.x + ARROW_SIZE.x + 4, w.position.y - BAR_HEIGHT - 3, w.size.x - 2 * (ARROW_SIZE.x + 4), BAR_HEIGHT)

func _left_arrow(row: Dictionary) -> Rect2:
	var bar = _bar_rect(row)
	return Rect2(bar.position.x - ARROW_SIZE.x - 4, bar.position.y + BAR_HEIGHT / 2 - ARROW_SIZE.y / 2, ARROW_SIZE.x, ARROW_SIZE.y)

func _right_arrow(row: Dictionary) -> Rect2:
	var bar = _bar_rect(row)
	return Rect2(bar.end.x + 4, bar.position.y + BAR_HEIGHT / 2 - ARROW_SIZE.y / 2, ARROW_SIZE.x, ARROW_SIZE.y)

#the row's area that takes the wheel: its cards and its bar
func _wheel_rect(row: Dictionary) -> Rect2:
	var w: Rect2 = row["window"]
	var top = _left_arrow(row).position.y
	return Rect2(w.position.x, top, w.size.x, w.end.y - top)

func _draw():
	for grid in _rows:
		var row = _rows[grid]
		var bar = _bar_rect(row)
		draw_rect(bar, Color(0.07, 0.09, 0.16, 0.85), true)
		var fraction = float(row["capacity"]) / row["count"]
		var thumb_w = max(bar.size.x * fraction, 24.0)
		var thumb_x = bar.position.x + (bar.size.x - thumb_w) * (float(row["offset"]) / max(row["max_offset"], 1))
		draw_rect(Rect2(thumb_x, bar.position.y, thumb_w, bar.size.y), GOLD, true)
		draw_rect(bar, Color(GOLD.r, GOLD.g, GOLD.b, 0.6), false, 1.0)
		for side in [-1, 1]:
			var r = _left_arrow(row) if side < 0 else _right_arrow(row)
			var enabled = row["offset"] > 0 if side < 0 else row["offset"] < row["max_offset"]
			draw_circle(r.position + r.size / 2, r.size.x / 2, Color(0.07, 0.09, 0.16, 0.92))
			draw_arc(r.position + r.size / 2, r.size.x / 2, 0, TAU, 24, GOLD if enabled else Color(0.45, 0.48, 0.55), 1.5, true)
			var c = r.position + r.size / 2
			var tip = c + Vector2(4 * side, 0)
			var back = c - Vector2(3 * side, 0)
			draw_colored_polygon(PoolVector2Array([tip, back + Vector2(0, -4), back + Vector2(0, 4)]),
					GOLD if enabled else Color(0.45, 0.48, 0.55))

func _input(event):
	if !(event is InputEventMouseButton) or !event.pressed or _rows.empty():
		return
	var window = cfc.get_modal_menu()
	if window and window.visible:
		return
	var p = get_global_mouse_position()
	for grid in _rows:
		var row = _rows[grid]
		if event.button_index in [BUTTON_WHEEL_UP, BUTTON_WHEEL_DOWN, BUTTON_WHEEL_LEFT, BUTTON_WHEEL_RIGHT]:
			if _wheel_rect(row).has_point(p):
				scroll(grid, -1 if event.button_index in [BUTTON_WHEEL_UP, BUTTON_WHEEL_LEFT] else 1)
				get_tree().set_input_as_handled()
				return
		elif event.button_index == BUTTON_LEFT:
			var step = 0
			if _left_arrow(row).grow(2).has_point(p):
				step = -1
			elif _right_arrow(row).grow(2).has_point(p):
				step = 1
			elif _bar_rect(row).grow(Vector2(0, 6).y).has_point(p):
				#a page towards the click
				var bar = _bar_rect(row)
				var thumb_center = bar.position.x + bar.size.x * (float(row["offset"]) / max(row["max_offset"], 1))
				step = row["capacity"] * (-1 if p.x < thumb_center else 1)
			if step:
				scroll(grid, step)
				get_tree().set_input_as_handled()
				return
