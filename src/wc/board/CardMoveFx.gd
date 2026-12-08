# Cards moving between the decks, discard piles and hands, shown (UI 3-9).
#
# The piles are small and side by side: a card the engine moves from a deck
# to a discard pile, or from a discard pile to a hand, travelled a few
# pixels and the player saw nothing (Black Cat: "discard the top 2 cards of
# your deck, add each card with a printed mental resource to your hand").
# Every such move, whatever the card that caused it, is now shown the same
# way: the source pile lights up, a picture of the card lifts out of it,
# holds a moment, then flies to where it went (the destination lights up).
# Several moves follow one another (STAGGER apart), in the engine's order.
# A card taken back from a discard pile (discard -> hand) is the one an
# effect chose: it gets a gold highlight and holds a little longer.
#
# Read from the engine only: its own move signals (card_moved_to_pile /
# card_moved_to_hand, with their source and destination containers). The
# card itself is moved by the engine as before, at the same time: the
# picture is a separate drawing (no node, no card), it takes no input and
# changes nothing in the game, nothing waits for it.
#
# What is shown:
# - a move out of a pile (deck / discard / reveal area): the picture flies
#   (deck -> discard, discard -> hand, deck -> hand of another...)
# - a move the engine already shows (a draw into my visible hand, a card
#   played, a card discarded from play or hand): the piles light up only
# - its face only when the card is public at one end of the move (a face up
#   pile: a discard pile); otherwise its back (a card going from a deck to a
#   hand stays hidden; nothing new is shown to anyone)
# - only piles shown on this screen (another player's field: nothing)
#
# Created by the NotificationLayer.
#(no class_name: loaded with preload(), keeps project.godot unchanged)
extends Node2D

const _COMIC = preload("res://src/wc/ComicTheme.gd")

#timing (seconds): the picture lifts out, holds (longer when chosen), flies
const LIFT_TIME := 0.14
const HOLD_TIME := 0.12
const CHOSEN_HOLD_TIME := 0.4
const FLY_TIME := 0.2
#one move after the other
const STAGGER := 0.15
#a pile lighting up
const PILE_GLOW_TIME := 0.35
#the picture held: its height (fraction of the view), how far above its
#pile (pixels)
const HOLD_HEIGHT_RATIO := 0.2
const LIFT_HEIGHT := 150.0
#more moves than this waiting (a deck shuffled...): the piles light up only
const MAX_WAITING := 6
#the back shown for a hidden card: the one of the pile it leaves (the same
#back the card showed in it: CardBacks.gd)
const _CARD_BACKS = preload("res://src/wc/CardBacks.gd")

#[{texture, from, to, start, chosen, to_visible}]
var _flights := []
#[{rect, start}]
var _glows := []
var _time := 0.0
var _next_start := 0.0
var _hooked := false

func _init():
	name = "CardMoveFx"
	#(windows pause the game: the pictures still finish)
	pause_mode = Node.PAUSE_MODE_PROCESS

func _ready():
	scripting_bus.connect("card_moved_to_pile", self, "_on_card_moved")
	scripting_bus.connect("card_moved_to_hand", self, "_on_card_moved")

func _process(delta: float) -> void:
	_time += delta
	for f in _flights.duplicate():
		if _time > f["start"] + _flight_length(f):
			_flights.erase(f)
	for g in _glows.duplicate():
		if _time > g["start"] + PILE_GLOW_TIME:
			_glows.erase(g)
	if _flights or _glows or _was_busy:
		update()
	_was_busy = !_flights.empty() or !_glows.empty()

var _was_busy := false

static func _flight_length(f) -> float:
	return LIFT_TIME + (CHOSEN_HOLD_TIME if f["chosen"] else HOLD_TIME) + FLY_TIME

#
# the engine's moves
#
func _on_card_moved(card, details) -> void:
	if !gameData.is_game_started() or !is_instance_valid(card) or !(details is Dictionary):
		return
	var source = cfc.NMAP.get(str(details.get("source", "")).to_lower())
	var destination = cfc.NMAP.get(str(details.get("destination", "")).to_lower())
	var from_pile = source is Pile
	var source_rect = _container_rect(source)
	var destination_rect = _container_rect(destination)
	#(shown on this screen only)
	if source_rect.size == Vector2() and destination_rect.size == Vector2():
		return
	var start = max(_time, _next_start)
	if !from_pile or source_rect.size == Vector2() or _waiting() >= MAX_WAITING:
		#a move the engine shows itself (or too many): the piles light up
		_glow(destination_rect, _time)
		return
	var public = _is_face_up_pile(source) or _is_face_up_pile(destination)
	#a hidden card drawn into my hand: the engine shows it coming (the piles
	#light up only)
	if !public and destination != null and destination.is_in_group("hands") and destination_rect.size != Vector2():
		_glow(source_rect, _time)
		_glow(destination_rect, _time)
		return
	var texture = _texture(card, public, source)
	if !texture:
		return
	_glow(source_rect, start)
	var chosen = _is_face_up_pile(source) and destination != null and destination.is_in_group("hands")
	var flight = {
		"texture": texture, "from": source_rect, "to": destination_rect,
		"start": start, "chosen": chosen,
	}
	_flights.append(flight)
	_glow(destination_rect, start + _flight_length(flight) - FLY_TIME * 0.3)
	_next_start = start + STAGGER

func _waiting() -> int:
	var n = 0
	for f in _flights:
		if f["start"] > _time:
			n += 1
	return n

func _glow(rect: Rect2, start: float) -> void:
	if rect.size != Vector2():
		_glows.append({"rect": rect, "start": start})

static func _is_face_up_pile(container) -> bool:
	return container is Pile and container.get("faceup_cards") == true

var _textures := {}
func _texture(card, face: bool, source = null):
	if !face:
		#(the pile's kind of back: never the card's own, it is hidden)
		var kind = _CARD_BACKS.kind_of_container(source)
		return _CARD_BACKS.texture(kind) if kind else _CARD_BACKS.texture_for_card(card)
	var texture = cfc.get_card_texture(card, true)
	if texture:
		return texture
	#(not cached for this card: its picture file)
	var filename = card.get_art_filename(true)
	if !filename:
		return null
	if !_textures.has(filename):
		var img = WCUtils.load_img(filename)
		if img:
			var tex = ImageTexture.new()
			tex.create_from_image(img)
			_textures[filename] = tex
		else:
			_textures[filename] = null
	return _textures[filename]

#a container's rectangle on the screen (empty when it isn't shown)
#(a container is an Area2D: its "control" child gives its area)
static func _container_rect(container) -> Rect2:
	if !(container is CardContainer) or !container.is_inside_tree() or !container.is_visible_in_tree():
		return Rect2()
	var control = container.get("control")
	if !(control is Control) or !control.is_visible_in_tree():
		return Rect2()
	var xform = container.get_global_transform_with_canvas()
	var a = xform.xform(control.rect_position)
	var b = xform.xform(control.rect_position + control.rect_size)
	var rect = Rect2(Vector2(min(a.x, b.x), min(a.y, b.y)), (b - a).abs())
	var view = container.get_viewport().get_visible_rect()
	if rect.size == Vector2() or !view.intersects(rect):
		return Rect2()
	return rect.clip(view)

#
# drawing
#
func _draw() -> void:
	for g in _glows:
		var k = (_time - g["start"]) / PILE_GLOW_TIME
		if k < 0 or k > 1:
			continue
		var c = _COMIC.GOLD
		draw_rect(g["rect"].grow(4 + 6 * k), Color(c.r, c.g, c.b, 0.8 * (1.0 - k)), false, 3.0)
	var view = get_viewport().get_visible_rect().size
	for f in _flights:
		var t = _time - f["start"]
		if t < 0:
			continue
		var tex_size = f["texture"].get_size()
		var aspect = tex_size.x / tex_size.y if tex_size.y else 0.72
		var held_size = Vector2(view.y * HOLD_HEIGHT_RATIO * aspect, view.y * HOLD_HEIGHT_RATIO)
		var from_size = Vector2(f["from"].size.y * aspect, f["from"].size.y)
		var from_c = f["from"].position + f["from"].size / 2
		var held_c = from_c + Vector2(0, -LIFT_HEIGHT)
		held_c.y = max(held_c.y, held_size.y / 2 + 8)
		held_c.x = clamp(held_c.x, held_size.x / 2 + 8, view.x - held_size.x / 2 - 8)
		var hold = CHOSEN_HOLD_TIME if f["chosen"] else HOLD_TIME
		var center: Vector2
		var size: Vector2
		var alpha = 1.0
		if t < LIFT_TIME:
			var k = _ease(t / LIFT_TIME)
			center = from_c.linear_interpolate(held_c, k)
			size = from_size.linear_interpolate(held_size, k)
		elif t < LIFT_TIME + hold:
			center = held_c
			size = held_size
		else:
			var k = _ease((t - LIFT_TIME - hold) / FLY_TIME)
			if f["to"].size == Vector2():
				#(where it went isn't on this screen: it fades out)
				center = held_c
				size = held_size
				alpha = 1.0 - k
			else:
				var to_size = Vector2(f["to"].size.y * aspect, f["to"].size.y) if f["to"].size.y < held_size.y else held_size * 0.5
				center = held_c.linear_interpolate(f["to"].position + f["to"].size / 2, k)
				size = held_size.linear_interpolate(to_size, k)
				alpha = 1.0 - 0.6 * k
		var rect = Rect2(center - size / 2, size)
		#hard comic shadow, the card, its outline (gold when chosen)
		draw_rect(Rect2(rect.position + _COMIC.BUTTON_SHADOW, rect.size), Color(_COMIC.INK.r, _COMIC.INK.g, _COMIC.INK.b, 0.6 * alpha), true)
		draw_texture_rect(f["texture"], rect, false, Color(1, 1, 1, alpha))
		var outline = _COMIC.GOLD if f["chosen"] and t >= LIFT_TIME else _COMIC.INK
		draw_rect(rect, Color(outline.r, outline.g, outline.b, alpha), false, 4.0 if f["chosen"] else 2.0)

static func _ease(k: float) -> float:
	k = clamp(k, 0.0, 1.0)
	return 1.0 - (1.0 - k) * (1.0 - k)
