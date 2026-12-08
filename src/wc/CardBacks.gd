# Card backs (UI 3-11, DESIGN_SYSTEM.md): which back a face down card shows,
# for every place that shows one (the card itself: CardBack.gd, the art of
# a face down card: CardTemplate.get_art_filename, the card moves:
# CardMoveFx, the stack event popups...). No file names anywhere else.
#
# Two kinds of back, from the deck the card belongs to, never from the card
# itself (a hidden card's back tells nothing about it: an obligation, a
# nemesis card, a player card shuffled into the encounter deck all show the
# encounter back while they are in it):
# - "hero": the players' decks, discard piles, hands (CHAMPIONS / HERO DECK)
# - "encounter": the villain's deck and discard pile, the encounter cards
#   dealt to the players, the boosts, set aside / victory display
#   (ENCOUNTER / VILLAIN DECK)
# A card out of a pile (a boost on the board, a face down card in play)
# keeps the kind of the last pile it was in (public: everyone saw where it
# came from); a card never in a pile: its side (player / villain).
#
# Not to be mixed up with the other side of a double sided card (hero /
# alter-ego, villain stages, main scheme stages: get_card_back_code()),
# which is a real card, untouched here.
#
# The pictures, first found:
# 1. user://Gfx/card_back_hero.png / card_back_encounter.png (a player's
#    own back for one kind; no import menu for these yet)
# 2. user://Gfx/card_back.png (the player's own back, Options > Mods >
#    IMPORT CARD BACK: both kinds, as before)
# 3. res://assets/card_backs/hero_back.png / encounter_back.png
# 4. res://assets/card_backs/generic_back.png (the former back, fallback)
# Textures are cached (cfc's external texture cache, Godot's resources).
#
#(no class_name: loaded with preload(), keeps project.godot unchanged)
extends Reference

const HERO := "hero"
const ENCOUNTER := "encounter"
const USER_ANY := "user://Gfx/card_back.png"
const USER_KIND := "user://Gfx/card_back_%s.png"
const DEFAULT := {
	HERO: "res://assets/card_backs/hero_back.png",
	ENCOUNTER: "res://assets/card_backs/encounter_back.png",
}
const FALLBACK := "res://assets/card_backs/generic_back.png"
#the card's remembered kind (the last pile it was in)
const META := "card_back_kind"

#piles of the encounter side (names, a hero's own ones end with its id:
#encounters_facedown2...). Checked first ("deck_villain" vs "deck2")
const ENCOUNTER_PILES := ["deck_villain", "discard_villain", "encounters_facedown", "encounters_reveal", "set_aside", "victory_display", "removed_from_game"]
#piles and hands of the players
const HERO_PILES := ["deck", "discard", "optional_deck", "optional_discard", "hand", "ghosthand"]

#the kind of back of a container's cards, "" when it has none of its own
#(the board, the temporary piles)
static func kind_of_container(container) -> String:
	#(piles and hands only; no class check: CardTemplate preloads this file)
	if !is_instance_valid(container) or !(container is Node):
		return ""
	if !container.is_in_group("piles") and !container.is_in_group("hands"):
		return ""
	var container_name = str(container.name).to_lower()
	for prefix in ENCOUNTER_PILES:
		if container_name.begins_with(prefix):
			return ENCOUNTER
	if container.is_in_group("hands"):
		return HERO
	for prefix in HERO_PILES:
		if container_name.begins_with(prefix):
			return HERO
	return ""

#a card got a new parent (CardTemplate): remember the kind of its pile
static func note_container(card) -> void:
	var kind = kind_of_container(card.get_parent())
	if kind:
		card.set_meta(META, kind)

#the kind of back this card shows when face down
static func kind_of_card(card) -> String:
	if !is_instance_valid(card):
		return HERO
	#a copy shown elsewhere (the focus view, a selection window): the
	#original's back
	var original = card.get("is_duplicate_of")
	if original and is_instance_valid(original) and original != card:
		return kind_of_card(original)
	var kind = kind_of_container(card.get_parent())
	if kind:
		return kind
	if card.has_meta(META):
		return card.get_meta(META)
	#never in a pile: its side (the villain's cards have no hero owner)
	if card.has_method("get_owner_hero_id") and card.get_owner_hero_id() <= 0:
		return ENCOUNTER
	return HERO

#the picture's file for a kind of back (see above)
static func filename(kind: String) -> String:
	if !(kind in DEFAULT):
		kind = HERO
	for path in [USER_KIND % kind, USER_ANY]:
		#(cached, a missing file too)
		if cfc.get_external_texture(path):
			return path
	if ResourceLoader.exists(DEFAULT[kind]):
		return DEFAULT[kind]
	return FALLBACK

static func filename_for_card(card) -> String:
	return filename(kind_of_card(card))

static func texture(kind: String) -> Texture:
	var path = filename(kind)
	if path.begins_with("user://"):
		return cfc.get_external_texture(path)
	return load(path) as Texture

static func texture_for_card(card) -> Texture:
	return texture(kind_of_card(card))

#the player's own back was changed (imported, deleted): forget the cached
#pictures (cards created from now on show the new one)
static func forget_user_backs() -> void:
	for path in [USER_ANY, USER_KIND % HERO, USER_KIND % ENCOUNTER]:
		cfc._card_texture_cache.erase(path)
		cfc._cropped_texture_cache.erase(path)
