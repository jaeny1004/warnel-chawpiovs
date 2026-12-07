# A chance to use an interrupt or a response, shown on the cards that can
# use it now (UI 3-8): a comic "!" burst at the card's top right corner,
# yellow for an interrupt, sky blue for a response, gently pulsing for as
# long as the chance lasts. It replaces the strong green outline these cards
# had (that outline is now a faint one, CFConst.CostsState.OK_INTERRUPT).
#
# Same rule for every card (hero, alter ego, ally, support, upgrade, a hand
# event...), nothing per character: which cards, the engine decides, exactly
# as it decides their outline (CardTemplate.display_play_highlight): an
# optional interrupt window of the stack, the cards it allows
# (get_allowed_interrupting_cards), whose costs can be paid
# (check_play_costs: OK). Nothing is computed again. The icon goes when that
# changes (used, PASS, the window over, the card gone, the step changed...),
# never after a delay. Interrupt or response: the ability's printed label
# (its "Interrupt" / "Response", English or Korean card text; a "Forced"
# one is never a chance).
#
# A forced interrupt / response gets no "!" while waiting (the player has no
# choice): when it does fire (the stack plays it itself, while it checks the
# forced interrupts), its card gets a short ivory pop.
#
# Display only: drawn over the board, it takes no mouse input (clicks and
# drags reach the card as before) and runs nothing. Multiplayer: only the
# cards of the hero(es) this client plays, when that hero is the one deciding
# (interrupting_hero_id); a card that isn't shown here (another field, a
# hidden hand) gets nothing, and the icons follow the cards on the screen.
#
# Created by the NotificationLayer.
#(no class_name: loaded with preload(), keeps project.godot unchanged)
extends Node2D

const _COMIC = preload("res://src/wc/ComicTheme.gd")

#the pulse: one beat every PULSE_PERIOD seconds, from 1 to 1 + PULSE_GROW
const PULSE_PERIOD := 1.0
const PULSE_GROW := 0.12
#the burst: its radius (fraction of the card's width on the screen, kept
#between ICON_MIN and ICON_MAX pixels), its spikes
const ICON_RATIO := 0.16
const ICON_MIN := 15.0
const ICON_MAX := 28.0
const SPIKES := 11
const INNER_RATIO := 0.64
#(a fixed irregular outline: a hand-drawn burst, the same every frame)
const SPIKE_JITTER := [1.0, 0.86, 1.1, 0.92, 1.04, 0.84, 1.12, 0.9, 1.0, 0.88, 1.08]
#a forced ability firing: its pop (seconds, growth)
const FORCED_TIME := 0.7
const FORCED_GROW := 0.6

const KIND_INTERRUPT := "interrupt"
const KIND_RESPONSE := "response"

var _time := 0.0
#{card: kind} shown now
var _shown := {}
#[{card, time}] forced abilities firing
var _forced := []
var _stack_hooked = null

func _init():
	name = "AbilityAlert"
	#windows pause the game: it must still see them open (and hide its
	#icons), not keep its last picture
	pause_mode = Node.PAUSE_MODE_PROCESS

func _process(delta: float) -> void:
	_time += delta
	_hook_stack()
	_shown = _usable_now()
	for f in _forced.duplicate():
		f["time"] += delta
		if f["time"] >= FORCED_TIME or !is_instance_valid(f["card"]):
			_forced.erase(f)
	update()

#
# which cards: the engine's answer
#
func _usable_now() -> Dictionary:
	var out = {}
	if !gameData.is_game_started() or !is_instance_valid(gameData.theStack):
		return out
	var stack = gameData.theStack
	#(a response chosen by its own target: whatever the stack's mode)
	out = _response_choice()
	if !stack.is_optional_interrupt_mode():
		return out
	#(the player deciding is played on this client)
	if !(stack.interrupting_hero_id in gameData.get_my_heroes()):
		return out
	#a window to answer, a card shown big: no icons over them
	var window = cfc.get_modal_menu()
	if window and window.visible:
		return out
	#(a card kept in view while it can be answered isn't in the way)
	var spotlight = get_parent().get_node_or_null("RevealSpotlight") if get_parent() else null
	if spotlight and spotlight.is_showing() and !spotlight.is_compact() and !spotlight.is_holding():
		return out
	for card in stack.get_allowed_interrupting_cards():
		if !is_instance_valid(card) or out.has(card) or !card.is_inside_tree() or !card.is_visible_in_tree():
			continue
		if card.check_play_costs() != CFConst.CostsState.OK:
			continue
		var kind = ability_kind(card)
		if kind:
			out[card] = kind
	return out

#a response the engine offers as its own choice (UI 3-9): a triggered
#ability waiting for this player to choose its target (Mockingbird: "after
#Mockingbird enters play, stun an enemy": its target arrow). The card that
#responds: a card in play this player controls, with a printed Response,
#targeting for something that isn't one of its basic powers
const BASIC_POWERS := ["attack", "thwart", "defend"]
func _response_choice() -> Dictionary:
	var out = {}
	if !gameData.is_targeting_ongoing():
		return out
	for card in get_tree().get_nodes_in_group("cards"):
		if !is_instance_valid(card):
			continue
		var arrow = card.get("targeting_arrow")
		if !is_instance_valid(arrow) or !arrow.get("is_targeting"):
			continue
		var definition = arrow.get("targeting_script_definition")
		var script_name = str(definition.get("name", "")) if definition is Dictionary else ""
		if script_name in BASIC_POWERS or !card.is_onboard() or !card.is_visible_in_tree():
			continue
		if !card.has_method("is_player_card") or !card.is_player_card():
			continue
		if !(card.get_controller_hero_id() in gameData.get_my_heroes()):
			continue
		if has_label(card, KIND_RESPONSE):
			out[card] = KIND_RESPONSE
	return out

#the card has this printed (not forced) ability
static func has_label(card, kind: String) -> bool:
	#(the text in the game is BBCode, "[b]Response[/b]"; the card data is
	#HTML, "<b>Response</b>")
	var text = str(card.get_property("text", "")).replace("[/b]", "</b>")
	for forced in ["Forced Interrupt", "Forced Response", "강제 난입", "강제 반응"]:
		text = text.replace(forced, "")
	if kind == KIND_RESPONSE:
		return text.find("Response</b>") >= 0 or text.find("반응</b>") >= 0
	return text.find("Interrupt</b>") >= 0 or text.find("난입</b>") >= 0

#this player can use a chance now (a "!" shown)
func has_chances() -> bool:
	return !_shown.empty()

#the card's chance: its printed ability label ("Interrupt" / "Response",
#"Hero ..." / "Alter-Ego ..." included, "Forced ..." excluded). A card with
#both: interrupt
static func ability_kind(card) -> String:
	#(the text in the game is BBCode, "[b]Response[/b]"; the card data is
	#HTML, "<b>Response</b>")
	var text = str(card.get_property("text", "")).replace("[/b]", "</b>")
	for forced in ["Forced Interrupt", "Forced Response", "강제 난입", "강제 반응"]:
		text = text.replace(forced, "")
	var interrupt = text.find("Interrupt</b>") >= 0 or text.find("난입</b>") >= 0
	var response = text.find("Response</b>") >= 0 or text.find("반응</b>") >= 0
	if interrupt:
		return KIND_INTERRUPT
	if response:
		return KIND_RESPONSE
	#(an ability without a printed label: an interrupt)
	return KIND_INTERRUPT

#
# forced abilities firing
#
func _hook_stack() -> void:
	if !is_instance_valid(gameData.theStack) or _stack_hooked == gameData.theStack:
		return
	_stack_hooked = gameData.theStack
	gameData.theStack.connect("script_added_to_stack", self, "_on_script_added")

#(the stack plays a forced interrupter itself, force_play_card: its card is
#the one allowed, while the stack checks the forced interrupts)
func _on_script_added(script) -> void:
	var stack = gameData.theStack
	if !is_instance_valid(stack) or stack.interrupt_mode != stack.InterruptMode.FORCED_INTERRUPT_CHECK:
		return
	if !script or !script.has_method("get_sceng"):
		return
	var sceng = script.get_sceng()
	var card = sceng.owner if sceng else null
	if !is_instance_valid(card) or !card.has_method("set_is_faceup"):
		return
	if card in stack.get_allowed_interrupting_cards():
		for f in _forced:
			if f["card"] == card and f["time"] < FORCED_TIME * 0.5:
				return
		_forced.append({"card": card, "time": 0.0})

#
# drawing
#
#the card's top right corner on the screen, and its width there
static func _corner(card) -> Array:
	var control = card.get_node_or_null("Control")
	if !control:
		return []
	var xform = card.get_global_transform_with_canvas()
	var size = control.rect_size
	var corner = xform.xform(Vector2(size.x, 0))
	var width = (xform.xform(Vector2(size.x, 0)) - xform.xform(Vector2())).length()
	return [corner, width]

func _draw() -> void:
	for card in _shown:
		if !is_instance_valid(card):
			continue
		var at = _corner(card)
		if !at:
			continue
		var radius = clamp(at[1] * ICON_RATIO, ICON_MIN, ICON_MAX)
		var beat = 0.5 * (1.0 - cos(TAU * fmod(_time, PULSE_PERIOD) / PULSE_PERIOD))
		var color = _COMIC.GOLD if _shown[card] == KIND_INTERRUPT else _COMIC.SKY
		#(just outside the corner: the card's text stays readable)
		_draw_burst(at[0] + Vector2(-radius * 0.35, radius * 0.35), radius * (1.0 + PULSE_GROW * beat), color, 1.0)
	for f in _forced:
		if !is_instance_valid(f["card"]) or !f["card"].is_visible_in_tree():
			continue
		var at = _corner(f["card"])
		if !at:
			continue
		var t = f["time"] / FORCED_TIME
		var radius = clamp(at[1] * ICON_RATIO, ICON_MIN, ICON_MAX) * (1.0 + FORCED_GROW * t)
		_draw_burst(at[0] + Vector2(-radius * 0.35, radius * 0.35), radius, _COMIC.IVORY, 1.0 - t * t)

func _burst_points(c: Vector2, radius: float) -> PoolVector2Array:
	var points = PoolVector2Array()
	for i in SPIKES * 2:
		var angle = -PI / 2 + i * PI / SPIKES
		var r = radius * (1.0 if i % 2 == 0 else INNER_RATIO) * SPIKE_JITTER[(i / 2) % SPIKE_JITTER.size()]
		points.append(c + Vector2(cos(angle), sin(angle)) * r)
	return points

func _draw_burst(c: Vector2, radius: float, color: Color, alpha: float) -> void:
	var ink = Color(_COMIC.INK.r, _COMIC.INK.g, _COMIC.INK.b, alpha)
	var fill = Color(color.r, color.g, color.b, alpha)
	#hard comic shadow, the burst, its thick outline
	var shadow = _burst_points(c + Vector2(3, 3), radius)
	draw_colored_polygon(shadow, Color(ink.r, ink.g, ink.b, 0.85 * alpha))
	var points = _burst_points(c, radius)
	draw_colored_polygon(points, fill)
	var outline = points
	outline.append(points[0])
	draw_polyline(outline, ink, max(2.0, radius * 0.12), true)
	#the "!": a tapered bar and a dot
	var top = c + Vector2(0, -radius * 0.5)
	var bottom = c + Vector2(0, radius * 0.14)
	var w_top = radius * 0.15
	var w_bottom = radius * 0.08
	draw_colored_polygon(PoolVector2Array([
		top + Vector2(-w_top, 0), top + Vector2(w_top, 0),
		bottom + Vector2(w_bottom, 0), bottom + Vector2(-w_bottom, 0)]), ink)
	draw_circle(c + Vector2(0, radius * 0.36), radius * 0.11, ink)
