#
# SettingsModel (UI 4-2-6, docs/SETTINGS_SYSTEM.md): what every key of
# settings.json is for, which ones the player settings show, the defaults
# of the player settings, the general reset and the checks of the
# developer's advanced settings. Data and rules only (no UI): the settings
# screen (SettingsPanel.gd), the developer menu and the tests use it.
#
# settings.json stays one file (cfc.game_settings, CFControl.save_settings):
# no key is renamed, removed or converted here. A hidden setting keeps its
# stored value.
#
#(no class_name: loaded with preload(), keeps project.godot unchanged)
extends Reference

const CATEGORIES := ["gameplay", "display", "sound", "language", "mods", "data"]

# the player settings, in the order of the screen. "kind": check (bool),
# choice (one of "values"), slider (number in "range")
const PLAYER_SETTINGS := [
	{"key": "announce_style", "category": "gameplay", "kind": "choice",
		"values": ["detailed", "auto"], "default": "detailed"},
	{"key": "notifications_level", "category": "gameplay", "kind": "choice",
		"values": ["noob", "normal", "expert"], "default": "normal"},
	{"key": "fullscreen", "category": "display", "kind": "check", "default": true},
	{"key": "animate_menu", "category": "display", "kind": "choice",
		"values": [0, 1, 2], "default": 2},
	{"key": "gui_card_focused_scale", "category": "display", "kind": "choice",
		"values": [1.5, 2, 2.5, 3], "default": 2},
	{"key": "glow_enabled", "category": "display", "kind": "check", "default": true},
	{"key": "gui_bigger_buttons", "category": "display", "kind": "check", "default": false},
	{"key": "show_hand_cards_preview", "category": "display", "kind": "check", "default": true},
	{"key": "music_volume", "category": "sound", "kind": "slider", "range": [0, 100], "default": 5},
	{"key": "sfx_volume", "category": "sound", "kind": "slider", "range": [0, 100], "default": 10},
	{"key": "lang", "category": "language", "kind": "choice",
		"values": ["en", "ko", "fr", "es"], "default": "en"},
	{"key": "enable_fanmade_sets", "category": "mods", "kind": "check", "default": false},
	{"key": "enable_beta_sets", "category": "mods", "kind": "check", "default": false},
]

# the language names, each in its own language (never translated)
const LANGUAGE_NAMES := {"en": "English", "ko": "한국어", "fr": "Français", "es": "Español"}

# every known key of settings.json (docs/SETTINGS_SYSTEM.md, 2)
#   player      in the player settings (PLAYER_SETTINGS)
#   developer   the developer menu (Advanced / Debug / Performance)
#   state       kept by the game itself, never shown as a setting
#   legacy      the old Adventure Mode unlocks (progress.json has them now;
#               kept for the recovery of an unreadable progress.json)
#   unused      read by nothing any more: hidden, the stored value is kept
#   dangerous   changing it can break loading or the network: developer
#               menu only (Advanced), never in the player settings
const CLASSIFICATION := {
	"announce_style": "player",
	"notifications_level": "player",
	"fullscreen": "player",
	"animate_menu": "player",
	"gui_card_focused_scale": "player",
	"glow_enabled": "player",
	"gui_bigger_buttons": "player",
	"show_hand_cards_preview": "player",
	"music_volume": "player",
	"sfx_volume": "player",
	"lang": "player",
	"enable_fanmade_sets": "player",
	"enable_beta_sets": "player",
	"glow_intensity": "developer",
	"focus_style": "developer",
	"fancy_movement": "developer",
	"hand_use_oval_shape": "developer",
	"perf_profiling": "developer",
	"enable_ingame_debug_textedit": "developer",
	"disable_card_images": "developer",
	"hide_folder_label": "developer",
	"last_deck": "state",
	"dont_show_msg": "state",
	"announce_ignore_list": "state",
	"image_servers": "state",
	"unlocked_heroes": "legacy",
	"unlocked_villains": "legacy",
	"hero_victories": "legacy",
	"heroes_used_for_unlocks": "legacy",
	"villain_defeats": "legacy",
	"villains_used_for_unlocks": "legacy",
	"adventure_mode": "unused",
	"toast_duration": "unused",
	"dl_cards_at_startup": "unused",
	"load_cards_online": "dangerous",
	"can_toggle_fullscreen": "dangerous",
	"database": "dangerous",
	"lobby_server": "dangerous",
	"server": "dangerous",
	"proxy_url": "dangerous",
	"decks_base_url": "dangerous",
	"decks_base_url_backup": "dangerous",
}

# the numbers of the developer's advanced settings: [min, max]
const RANGES := {
	"animate_menu": [0, 2],
	"glow_intensity": [0.0, 8.0],
	"gui_card_focused_scale": [1.0, 5.0],
	"music_volume": [0, 100],
	"sfx_volume": [0, 100],
	"focus_style": [0, 3],
}

static func classify(key: String) -> String:
	return CLASSIFICATION.get(key, "developer")

static func player_setting(key: String) -> Dictionary:
	for s in PLAYER_SETTINGS:
		if s["key"] == key:
			return s
	return {}

static func settings_of(category: String) -> Array:
	var result = []
	for s in PLAYER_SETTINGS:
		if s["category"] == category:
			result.append(s)
	return result

# the default of a player setting on this device (the per OS defaults of
# CFConst.OS_DEFAULT_SETTINGS win, as at the first start)
static func default_value(key: String):
	var s = player_setting(key)
	var value = s.get("default")
	for feature in CFConst.OS_DEFAULT_SETTINGS:
		if cfc.os_has_feature(feature) and CFConst.OS_DEFAULT_SETTINGS[feature].has(key):
			return CFConst.OS_DEFAULT_SETTINGS[feature][key]
	return value

# the general reset (Settings > Data): the player settings go back to their
# defaults, everything else of settings.json stays (decks, the last decks
# used, the hidden tips, the servers, the legacy unlocks...). progress.json,
# Decks/, Saves/, Gfx/ are files of their own: never touched. The language
# is kept (the screen would change language under the player's hands).
# Returns the keys changed. Writes nothing: the caller saves.
static func reset_player_settings(settings: Dictionary, keep := ["lang"]) -> Array:
	var changed = []
	for s in PLAYER_SETTINGS:
		var key = s["key"]
		if key in keep:
			continue
		var value = default_value(key)
		if !settings.has(key) or str(settings[key]) != str(value):
			changed.append(key)
		settings[key] = value
	return changed

# the keys the developer's advanced settings list: what the player settings
# don't manage, not the game's own state, not the legacy unlocks
static func advanced_keys(settings: Dictionary) -> Array:
	var result = []
	for key in settings.keys():
		var kind = classify(key)
		if kind in ["player", "state", "legacy"]:
			continue
		if !(typeof(settings[key]) in [TYPE_STRING, TYPE_BOOL, TYPE_INT, TYPE_REAL]):
			continue
		result.append(key)
	result.sort()
	return result

# a value typed in the advanced settings: {"ok", "value", "error"}.
# The type of the stored value is kept (a number stays a number, an integer
# an integer); the known numbers are checked against RANGES
static func validate_advanced(key: String, text: String, old_value) -> Dictionary:
	match typeof(old_value):
		TYPE_BOOL:
			return {"ok": true, "value": text == "true", "error": ""}
		TYPE_STRING:
			return {"ok": true, "value": text, "error": ""}
		TYPE_INT, TYPE_REAL:
			var t = text.strip_edges()
			var value
			if t.is_valid_integer():
				value = int(t)
				if typeof(old_value) == TYPE_REAL:
					value = float(value)
			elif t.is_valid_float():
				if typeof(old_value) == TYPE_INT:
					return {"ok": false, "value": old_value, "error": "%s: a whole number is expected" % key}
				value = float(t)
			else:
				return {"ok": false, "value": old_value, "error": "%s: not a number (\"%s\")" % [key, t]}
			if RANGES.has(key):
				var r = RANGES[key]
				if value < r[0] or value > r[1]:
					return {"ok": false, "value": old_value,
						"error": "%s: out of range (%s to %s)" % [key, str(r[0]), str(r[1])]}
			return {"ok": true, "value": value, "error": ""}
	return {"ok": false, "value": old_value, "error": "%s: this kind of value can't be edited here" % key}

# the files of the user folder (Settings > Data): name, what it holds,
# what the general reset does to it
const DATA_FILES := [
	["settings.json", "The settings of this screen, the language, the last decks used, the hidden tips, the server addresses.", "Only the settings of this screen go back to their defaults."],
	["progress.json", "Your progress: unlocked heroes and villains, cards, challenges, play records (with progress.json.bak, its previous copy).", "Never changed."],
	["Decks/", "Your decks (one file each) and the built-in decks.", "Never changed."],
	["Saves/", "The games saved with Save in a game.", "Never changed."],
	["Gfx/", "Your own wallpaper and card backs (User graphics).", "Never changed."],
	["cache/", "Card data prepared for a faster start; made again when missing.", "Never changed (Clear cache empties it)."],
	["Sets/", "The card data and the downloaded card images.", "Never changed."],
]
