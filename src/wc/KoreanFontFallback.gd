# Adds a Korean (Hangul) fallback font to the game's DynamicFonts.
#
# None of the game's fonts contain Hangul glyphs. Instead of replacing them,
# the Korean font is added as a DynamicFont *fallback*: characters found in
# the original font (Latin, accents...) are still drawn with it, and only
# missing characters (Hangul) are drawn with the fallback. The fallback was
# measured not to change the ascent, descent, height or Latin string widths
# of the game's fonts, so English/French/Spanish layouts are unchanged.
#
# Covered:
# - fonts of the darktheme theme (main menu, buttons, card text...), patched
#   once at startup. Fonts duplicated from it later (e.g. CardFront) inherit
#   the fallback
# - fonts set in scenes (custom_fonts/*), patched when the node enters the tree
# - fonts created in code by cfc.get_font()
# Not covered: fonts set with add_font_override() after the node entered the
# tree, unless duplicated from an already patched font.
#
# Font: Nanum Gothic Regular, SIL Open Font License 1.1 (fonts/korean/OFL.txt)
# Source: https://github.com/google/fonts/tree/main/ofl/nanumgothic
extends Node

const KOREAN_FONT_PATH := "res://fonts/korean/NanumGothic-Regular.ttf"
const THEME_PATHS := ["res://themes/darktheme/darktheme.theme"]
const FONT_PROPERTIES := [
	"custom_fonts/font",
	"custom_fonts/normal_font",
	"custom_fonts/bold_font",
	"custom_fonts/italics_font",
	"custom_fonts/bold_italics_font",
	"custom_fonts/mono_font",
	"custom_fonts/title_font",
]

var _korean_font_data: DynamicFontData = null
#patched themes are kept here so that they stay loaded (and patched)
var _patched_themes := {}

func _ready():
	_korean_font_data = load(KOREAN_FONT_PATH)
	if !_korean_font_data:
		push_warning("Korean fallback font not found: " + KOREAN_FONT_PATH)
		return
	for path in THEME_PATHS:
		add_fallback_to_theme(load(path))
	# warning-ignore:return_value_discarded
	get_tree().connect("node_added", self, "_on_node_added")

#adds the Korean fallback to a font, once. Does nothing for non dynamic fonts
func add_fallback_to(font) -> void:
	if !_korean_font_data or !(font is DynamicFont):
		return
	for i in font.get_fallback_count():
		if font.get_fallback(i) == _korean_font_data:
			return
	font.add_fallback(_korean_font_data)

func add_fallback_to_theme(theme: Theme) -> void:
	if !theme or _patched_themes.has(theme.get_instance_id()):
		return
	_patched_themes[theme.get_instance_id()] = theme
	add_fallback_to(theme.default_font)
	for type in theme.get_type_list(""):
		for font_name in theme.get_font_list(type):
			add_fallback_to(theme.get_font(font_name, type))

func _on_node_added(node: Node) -> void:
	if !(node is Control):
		return
	if node.theme:
		add_fallback_to_theme(node.theme)
	for property in FONT_PROPERTIES:
		add_fallback_to(node.get(property))
