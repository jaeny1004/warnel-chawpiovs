# Debug tool: shows sample Korean text with the game's real fonts, to check
# that the Hangul fallback font (KoreanFontFallback.gd) renders correctly.
# Each row also shows Latin text, which must look exactly as before.
#
# Run (from the editor: open this scene and press F6, or from a terminal):
#   <godot> --path <project> res://src/wc/debug/KoreanFontPreview.tscn
# A screenshot is saved to user://korean_font_preview.png.
# Add --korean-font-preview-quit to quit once the screenshot is saved.
extends Control

const KOREAN_SAMPLE := "한글 표시 확인: 스파이더맨, 악당, 위협 3"
const LATIN_SAMPLE := "Spider-Man / Héros / Acción"
const SCREENSHOT_PATH := "user://korean_font_preview.png"

onready var rows: VBoxContainer = $Margin/Rows

func _ready():
	var theme_fonts := {
		"theme Button/font": theme.get_font("font", "Button"),
		"theme Label/font (card name, via CardFront)": theme.get_font("font", "Label").duplicate(),
		"theme OptionButton/font (language menu)": theme.get_font("font", "OptionButton"),
		"theme WindowDialog/title_font": theme.get_font("title_font", "WindowDialog"),
	}
	_add_header("Theme fonts (darktheme.theme)")
	for label in theme_fonts:
		_add_label_row(label, theme_fonts[label])

	_add_header("Scene fonts (custom_fonts in .tscn)")
	_add_label_row("MainMenu.tscn MainTitle", _get_scene_font("res://src/wc/MainMenu.tscn", "MainTitle"))
	_add_label_row("CardFront.tscn Cost", _get_scene_font("res://src/wc/CardFront.tscn", "Cost"))

	_add_header("Fonts created in code (cfc.get_font)")
	_add_label_row("Bangers 32", cfc.get_font("res://fonts/Bangers-Regular.ttf", 32))
	_add_label_row("Reggae One 16", cfc.get_font("res://fonts/ReggaeOne-Regular.ttf", 16))

	_add_header("Card text (RichTextLabel, fonts duplicated from the theme like CardFront)")
	var rich := RichTextLabel.new()
	rich.bbcode_enabled = true
	rich.fit_content_height = true
	rich.rect_min_size = Vector2(900, 0)
	for font_type in ["normal_font", "bold_font", "italics_font"]:
		rich.add_font_override(font_type, theme.get_font(font_type, "RichTextLabel").duplicate())
	rich.bbcode_text = "[b]대응[/b]: 악당이 당신에게 공격을 시작한 후, 카드 1장을 뽑습니다. [i]거미 감각[/i]\n" \
		+ "[b]Response[/b]: after the villain initiates an attack against you, draw 1 card."
	rows.add_child(rich)

	_print_font_report()
	yield(get_tree(), "idle_frame")
	yield(get_tree(), "idle_frame")
	yield(VisualServer, "frame_post_draw")
	_save_screenshot()
	if "--korean-font-preview-quit" in OS.get_cmdline_args():
		get_tree().quit()

func _add_header(text: String) -> void:
	var header := Label.new()
	header.text = "== " + text
	header.modulate = Color(1, 0.8, 0.3)
	rows.add_child(header)

func _add_label_row(description: String, font: Font) -> void:
	var row := HBoxContainer.new()
	var name_label := Label.new()
	name_label.text = description
	name_label.rect_min_size = Vector2(420, 0)
	row.add_child(name_label)
	var sample := Label.new()
	sample.text = KOREAN_SAMPLE + "   " + LATIN_SAMPLE
	if font:
		sample.add_font_override("font", font)
	row.add_child(sample)
	rows.add_child(row)

func _get_scene_font(scene_path: String, node_name: String) -> Font:
	var state: SceneState = load(scene_path).get_state()
	for i in state.get_node_count():
		if state.get_node_name(i) != node_name:
			continue
		for p in state.get_node_property_count(i):
			if state.get_node_property_name(i, p) == "custom_fonts/font":
				var font = state.get_node_property_value(i, p)
				#scene fonts are patched when their node enters the tree:
				#do it here since the node itself is not instanced
				cfc.korean_font_fallback.add_fallback_to(font)
				return font
	return null

#console report: does each font have the fallback, and does it find Hangul
func _print_font_report() -> void:
	for row in rows.get_children():
		if !(row is HBoxContainer):
			continue
		var font = row.get_child(1).get_font("font")
		var has_fallback = font is DynamicFont and font.get_fallback_count() > 0
		var hangul_width = font.get_string_size("한").x
		print("[korean font preview] %s | %s | fallback: %s | width of '한': %s" \
			% [row.get_child(0).text, font.get_class(), str(has_fallback), str(hangul_width)])

func _save_screenshot() -> void:
	var image := get_viewport().get_texture().get_data()
	image.flip_y()
	var err = image.save_png(SCREENSHOT_PATH)
	print("[korean font preview] screenshot saved to %s (%s)" % [SCREENSHOT_PATH, "ok" if err == OK else "error " + str(err)])
