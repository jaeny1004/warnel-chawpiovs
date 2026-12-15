# PROTOTYPE: layout of the Korean card overlay (see KoreanCardOverlay.gd).
#
# Instead of per-card coordinates, a card uses its type's template, which
# only gives the regions of the card image (title band, type tag, text box)
# and the parts that must never be covered (keep_out: e.g. an ally's health).
# Where the English text actually is inside those regions, and which parts
# of the regions are free of text (used to hide it), is measured on the
# card image itself. Per-card overrides are possible but should stay rare.
#
# All coordinates are "card units": the card image scaled to 300x419.
# Horizontal cards (main schemes) are stored turned a quarter turn in that
# portrait image (their text reads upwards): their templates are "rotated",
# with coordinates in LANDSCAPE_UNITS (the card as it is read), and are
# analyzed on the image turned back (see analyze()).
extends Reference

const CARD_UNITS := Vector2(300, 419)
const LANDSCAPE_UNITS := Vector2(419, 300)
#images with another aspect ratio (other image servers, borders...) are
#not handled: no overlay for them
const MAX_ASPECT_DIFFERENCE := 0.02

#which cards get the overlay. The template always comes from the card's
#type_code, and a card always needs Korean data (Lang/card_data_ko.json).
#- "allowlist": only the cards of ENABLED_CARDS (current, verified cards)
#- "auto": every card with Korean data and a template (not enabled yet)
const ROLLOUT_MODE := "allowlist"
#UI 4-3-5 (2026-12-09): emptied. The 151 core faces listed here were reviewed
#and their hashes recorded in Lang/card_review_ko.json (--approve
#--migrate-legacy, all MIGRATED), so they stay approved only while their
#inputs are those reviewed. The old list: _ui_reference/backups/ui_435_apply/
#repo/KoreanCardLayout.gd. Never add IDs here (that skips the input check).
const ENABLED_CARDS := []

#printed parts that always stay in English, even with Korean data
#(localization policy: character names and subnames are not translated).
#Templates can add their own (keep_english): identities keep their name
const KEEP_ENGLISH := ["subname"]

#shared styles (card units). The text box of allies, supports and upgrades
#ends at x 274: their frame has a dark line at x 284+ (events: none)
const NAME_STYLE := {"size": 18.5, "min_size": 12.0, "color": Color("3a3637"), "max_width": 210}
const TYPE_STYLE := {"size": 10.0, "color": Color("f4f2f0")}
const TRAITS_STYLE := {"size": 10.5, "color": Color("1e1d1b")}
const ABILITY_STYLE := {"size": 14.0, "min_size": 10.0, "line_height": 1.15, "left": 27, "right": 278, "color": Color("1e1d1b"), "paragraph_gap": 0.35}
const FLAVOR_STYLE := {"size": 11.0, "min_size": 8.5, "line_height": 1.2, "left": 29, "right": 278, "color": Color("3c3a38"), "gap": 6}
#black type tag (EVENT, ALLY, SUPPORT): same place on these frames
#UI 4-3-5d (R6): adaptive_tag: when the fixed rows fail, the band's rows
#are measured (later packs print it up to 8 rows higher, 16016)
const TYPE_TAG := {"region": Rect2(2, 57, 64, 13), "ink": "light", "adaptive_tag": true, "adaptive_window": Vector2(10, 8)}

#identity cards (hero and alter-ego sides), measured on Spider-Man / Peter
#Parker: both sides share the frame, only the stats on the left differ (out
#of the regions). The name stays in English (no "title": never covered),
#and so do the stats and HAND SIZE / HIT POINTS line under the text box
const IDENTITY_TEMPLATE := {
	"keep_english": ["name"],
	#dark tag right of the art (HERO, ALTER-EGO): dark from x 205 to 263,
	#lighter at both ends (gradient: not used to hide the text); English
	#text centered, y 242-249
	"type_tag": {"region": Rect2(205, 241, 59, 10), "ink_rows": Vector2(241, 250), "ink": "light"},
	#traits line on a grey strip at the top of the box (y 262-276, darker
	#than the box): hidden by stretching the strip's own text-free columns,
	#not by the box's white rows
	"traits": {"region": Rect2(24, 263, 246, 14), "ink_rows": Vector2(265, 277), "ink": "dark"},
	#text box under the strip; its right side is a slanted dark line (x 273+)
	#and the box's rounded bottom starts at y 370. A long flavor goes down to
	#y ~381 with its descenders (Jennifer Walters): the region goes down to
	#y 385, the rounded bottom's border is frame there (frame_components,
	#looked for from y 366 only: never covered, never taken for text)
	#keep_out: the hero icon over the box's bottom right corner (from y 372,
	#x 255+ on every identity measured; no text there): never text, never
	#covered
	"text_box": {"region": Rect2(22, 279, 250, 107), "ink_columns": Vector2(24, 270), "ink": "dark",
			"frame_components": true, "frame_scan_top": 366, "keep_out": [Rect2(250, 371, 22, 16)]},
	"type_style": {"size": 10.0, "min_size": 7.0, "color": Color("f4f2f0"), "max_width": 50, "align": "center"},
	"traits_style": TRAITS_STYLE,
	"ability_style": {"size": 14.0, "min_size": 10.0, "line_height": 1.15, "left": 27, "right": 268, "color": Color("1e1d1b"), "paragraph_gap": 0.35},
	"flavor_style": {"size": 11.0, "min_size": 8.5, "line_height": 1.2, "left": 29, "right": 268, "color": Color("3c3a38"), "gap": 6},
}

#text styles of the encounter frames (villains, minions, treacheries)
const ENCOUNTER_ABILITY_STYLE := {"size": 14.0, "min_size": 10.0, "line_height": 1.15, "left": 30, "right": 270, "color": Color("1e1d1b"), "paragraph_gap": 0.35}
const ENCOUNTER_FLAVOR_STYLE := {"size": 11.0, "min_size": 8.5, "line_height": 1.2, "left": 30, "right": 270, "color": Color("3c3a38"), "gap": 6}

#villains and minions (encounter cards), measured on Rhino (I, II) and Hydra
#Mercenary: same frame. Name, stage number, SCH / ATK, the minion's health
#badge, the boost icons and the footer (set number, HIT POINTS) stay as
#printed; only the type tag and the text box are translated
const ENCOUNTER_TEMPLATE := {
	"keep_english": ["name"],
	#dark tag under the name (VILLAIN, MINION): dark from x 0 to 79, text
	#left aligned from x 13, y 45-52
	"type_tag": {"region": Rect2(2, 42, 76, 12), "ink_rows": Vector2(43, 53), "ink": "light", "adaptive_tag": true, "adaptive_window": Vector2(8, 8)},
	#white box from y 247 (under its shaded top border) to y 390 (footer
	#from y 393); traits are the first paragraph. Right side shaded from x
	#275. The minion's health badge (x 228-268, y 205-258) overlaps its top
	#right corner (villains have none there: the keep_out area holds no text)
	#The traits line is only 6-7 rows above the text (Hydra Mercenary, Rhino
	#II): the first paragraph (the one line of traits) ends at a 4 rows gap
	#UI 4-3-5a: boost abilities of minions are printed under a line, as on
	#treacheries (Weapons Runner, Radioactive Man, Whirlwind, Tiger Shark,
	#Melter: line x ~28-262, 87%+ of ink_columns): rule_lines
	"text_box": {"region": Rect2(10, 248, 264, 142), "ink_columns": Vector2(14, 272), "ink": "dark",
			"keep_out": [Rect2(224, 200, 50, 62)], "first_paragraph_gap_rows": 3, "rule_lines": true},
	"type_style": TYPE_STYLE,
	"traits_style": TRAITS_STYLE,
	"ability_style": ENCOUNTER_ABILITY_STYLE,
	"flavor_style": ENCOUNTER_FLAVOR_STYLE,
}

#treacheries (encounter cards), measured on Hard to Keep Down and Stampede
#(Rhino), checked on Explosion, False Alarm (Bomb Scare) and Advance
#(standard): the villain / minion frame (same TREACHERY tag under the name,
#text y 44-52 from x 13; the art starts at x ~80), but the art goes lower
#and there is no health badge. Name, art, the footer (set name and number,
#from y 393) and the boost icons at its right end (from y 392, x 266+) stay
#as printed; only the type tag and the text box are translated
const TREACHERY_TEMPLATE := {
	"keep_english": ["name"],
	#text_inside: art reaching into the region (lighter than the tag) would
	#be taken for text there: the tag then stays in English
	"type_tag": {"region": Rect2(2, 42, 76, 12), "ink_rows": Vector2(43, 53), "ink": "light", "text_inside": true, "adaptive_tag": true, "adaptive_window": Vector2(8, 8)},
	#white box from y 241 (under the art's shaded border, y 236-240) to y 392
	#(boost icons from y 392, footer from y 393); its right side is shaded
	#from x ~279. Rules text first (no traits on the core set treacheries),
	#flavor last; lines 4-6 rows apart, paragraphs 10+
	#The box gets slightly darker towards its bottom, where the text-free
	#rows used to hide the text are: repeated as is, their bottom row next to
	#their top row showed a line (source_mirror). The box's left border has
	#crack decorations up to x ~14: the region starts after them (text from
	#x 28)
	#Boost abilities are printed under a line across the box (Sweeping Swoop:
	#y 311, x 28 to the right border): rule_lines
	"text_box": {"region": Rect2(16, 242, 258, 148), "ink_columns": Vector2(18, 272), "ink": "dark", "source_mirror": true,
			"rule_lines": true},
	"type_style": TYPE_STYLE,
	"traits_style": TRAITS_STYLE,
	"ability_style": ENCOUNTER_ABILITY_STYLE,
	"flavor_style": ENCOUNTER_FLAVOR_STYLE,
}

#UI 4-3-5b: obligations (the hero's encounter card), measured on the five
#core obligations (01155, 01160, 01165, 01170, 01175): the treachery layout
#with the obligation frame's box. Its frame is a coloured band to y ~242
#and a grey border (y 243-246; left x 13-17, right x 278-281): the paper is
#x 18-277, y 247-393 (shaded towards its bottom). With the treachery box
#(from y 242, x 16) the Korean text started on the grey border and that
#border was covered (seen on the enlarged card)
const OBLIGATION_TEMPLATE := {
	"keep_english": ["name"],
	"type_tag": {"region": Rect2(2, 42, 76, 12), "ink_rows": Vector2(43, 53), "ink": "light", "text_inside": true, "adaptive_tag": true, "adaptive_window": Vector2(8, 8)},
	"text_box": {"region": Rect2(19, 248, 258, 144), "ink_columns": Vector2(20, 275), "ink": "dark", "source_mirror": true,
			"rule_lines": true},
	"type_style": TYPE_STYLE,
	"traits_style": TRAITS_STYLE,
	"ability_style": ENCOUNTER_ABILITY_STYLE,
	"flavor_style": ENCOUNTER_FLAVOR_STYLE,
}

#attachments (encounter cards), measured on Armored Rhino Suit, Charge,
#Enhanced Ivory Horn (Rhino) and Concussion Blasters (Under Attack): the
#upgrade frame's layout. The name is printed reading upwards in a white band
#on the left (kept in English: never covered) and the ATTACHMENT tag, also
#reading upwards, on a dark band right of it. The ATK / SCH modifier badge
#(bottom left, x <= 44), the footer (set name and number, from y 394) and
#the boost icons (bottom right, from y 391) are out of the regions
const ATTACHMENT_TEMPLATE := {
	"keep_english": ["name"],
	#UI 4-3-5d (R7): the ATK / SCH badge (to u ~58) is gone around (see
	#KoreanCardOverlay wrap_left_frame), not a limit for the whole width
	"wrap_left_frame": 14,
	#dark band x 43-58 from y ~112 (above: the frame's slanted light line),
	#light frame line at x 59-60; ATTACHMENT at x 47-55, y 142-190
	"type_tag": {"region": Rect2(45, 114, 13, 84), "ink_columns": Vector2(46, 56), "ink": "light",
			"orientation": "vertical", "text_inside": true},
	#white box x 44-284 (shaded from x 285), y 200-393; its top rows (y
	#200-209) are a shaded border. Traits line first (centered, y 212-220),
	#only 6 rows above the rules text (first_paragraph_gap_rows, as on
	#villains); the box gets slightly darker downwards (source_mirror).
	#The ATK / SCH badge reaches into the box's bottom left corner (to x ~58,
	#from y ~340: 01099, 01100, 01153): ink touching the region's border is
	#frame (frame_components, as on side schemes): never taken for text nor
	#covered, and the Korean text stops above it. The background rows must
	#be clean over the whole width (source_full_width)
	#UI 4-3-5d: a printed icon between the paragraphs (Galactic Artifacts,
	#16120-16128: the artifact's symbol, 16124 / 16126) is a picture (a
	#narrow block of 14+ ink rows): never covered, the Korean lines go
	#around it (inline_graphics). Wide blocks stay text (graphic_soft)
	"text_box": {"region": Rect2(48, 210, 234, 178), "ink_columns": Vector2(50, 280), "ink": "dark",
			"first_paragraph_gap_rows": 3, "source_mirror": true, "frame_components": true,
			"source_full_width": true, "rule_lines": true,
			"graphic_min_rows": 14, "graphic_max_width": 40, "graphic_soft": true,
			#UI 4-3-5d: English residue counted from the region's left edge
			#(the teal left border u 44-47 is no text: KoreanCardOverlay)
			"residue_from_region": true,
			#UI 4-3-5d: border columns down the whole region (frame) and
			#those from u 280 are left out of the background rows check, as
			#on the cracked frame (12028, 14027: every row was inked)
			"source_skip_frame_columns": true, "source_right": 279},
	"inline_graphics": true,
	#UI 4-3-4b: the frame of The Rise of Red Skull (trors: 04117-04119,
	#04132-04135; template_variant() "cracked") has cracks from the right
	#border into the box's top right corner (u ~265-278, v ~222-245), whose
	#thin tips were taken for text, and border lines down the box's sides
	#(left x ~40-46, right from x ~280) that put ink on every row over the
	#region's width (no background rows). Only for that frame: on the core
	#frame (Genetically Enhanced) the same rules changed how the paragraphs
	#were found
	"variants": {"cracked": {"text_box": {"region": Rect2(48, 210, 234, 178), "ink_columns": Vector2(50, 280), "ink": "dark",
			"first_paragraph_gap_rows": 3, "source_mirror": true, "frame_components": true,
			"source_full_width": true, "rule_lines": true,
			#the frame's parts also grow through faint pixels (gaps of up to
			#FAINT_BRIDGE), in the box's top rows only
			"frame_connect_faint": true, "frame_connect_faint_bottom": 250, "residue_from_region": true,
			#columns where the frame runs down the whole region, and those
			#from x 280, are left out of the background rows check
			"source_skip_frame_columns": true, "source_right": 279},
			#the Korean text stays left of the cracks (from x 267), which
			#are kept as printed
			"ability_style": {"size": 14.0, "min_size": 10.0, "line_height": 1.15, "left": 56, "right": 264, "color": Color("1e1d1b"), "paragraph_gap": 0.35},
			"flavor_style": {"size": 11.0, "min_size": 8.5, "line_height": 1.2, "left": 56, "right": 264, "color": Color("3c3a38"), "gap": 6}}},
	"type_style": {"size": 10.0, "min_size": 7.0, "color": Color("f4f2f0"), "max_width": 60},
	"traits_style": TRAITS_STYLE,
	"ability_style": {"size": 14.0, "min_size": 10.0, "line_height": 1.15, "left": 56, "right": 279, "color": Color("1e1d1b"), "paragraph_gap": 0.35},
	"flavor_style": {"size": 11.0, "min_size": 8.5, "line_height": 1.2, "left": 56, "right": 279, "color": Color("3c3a38"), "gap": 6},
}

#main schemes (rotated: LANDSCAPE_UNITS, as the card is read), measured on
#The Break-In! 1B: the title, MAIN SCHEME tag, stage, threat values and set
#number are outside the text panel and stay as printed. In the panel the
#flavor comes first, then the rules text, printed bigger (lines 9-10 rows
#apart: paragraphs are told apart by gaps over 12 rows).
#The setup side (stage "1A"...: see template_variant()) has another frame:
#no picture in the panel, so the text goes further (to v 233), the flavor is
#only 12 rows above the rules, and the MAIN SCHEME tag text is further left
const MAIN_SCHEME_TEMPLATE := {
	"variants": {
		"setup": {
			#UI 4-3-5d: the setup sides' covers were fine; widening their
			#region (grey art right of the panel) left English letters
			#UI 4-3-5d: grows down only (27101a "encounter card.", 27116a:
			#their last line under the region stayed in English)
			"panel_probe": {"max_right": 218, "max_bottom": 280, "bottom_probe_width": 120},
			"type_tag": {"region": Rect2(10, 57, 105, 12), "ink_rows": Vector2(58, 68), "ink": "light", "text_inside": true, "edge_frame_trim": true, "adaptive_tag": true},
			#panel u 9-219, v 75-268 (the grey art starts at u 219). UI 4-3-5d
			#(R2): the English lines reach u 212-215 (45103a "villain") and v 262
			#(its last line): the region was u 17-206, v 80-259 and their ends
			#stayed. Art touching the region's border is frame (never covered)
			"text_box": {"region": Rect2(17, 80, 201, 187), "ink_columns": Vector2(19, 216), "ink": "dark", "paragraph_gap_rows": 11,
					"frame_components": true, "frame_scan_left": 8, "frame_scan_bottom": 272, "source_avoid_frame": true, "source_mirror": true, "frame_interior_guard": 60,
					"outside_text_check": {"below_to": 262, "below_width": 100}},
			"ability_style": {"size": 14.0, "min_size": 10.0, "line_height": 1.15, "left": 21, "right": 212, "color": Color("1e1d1b"), "paragraph_gap": 0.35},
			"flavor_style": {"size": 11.0, "min_size": 8.5, "line_height": 1.2, "left": 21, "right": 212, "color": Color("3c3a38"), "gap": 6},
			#the region before UI 4-3-5d (see KoreanCardOverlay.compute_plan)
			"text_box_fallback": {"region": Rect2(17, 80, 190, 180), "ink_columns": Vector2(19, 205), "ink": "dark", "paragraph_gap_rows": 11,
					"outside_text_check": {"below_to": 262, "below_width": 100}},
			"ability_style_fallback": {"size": 14.0, "min_size": 10.0, "line_height": 1.15, "left": 21, "right": 204, "color": Color("1e1d1b"), "paragraph_gap": 0.35},
			"flavor_style_fallback": {"size": 11.0, "min_size": 8.5, "line_height": 1.2, "left": 21, "right": 204, "color": Color("3c3a38"), "gap": 6},
		},
	},
	"rotated": true,
	"keep_english": ["name"],
	"flavor_first": true,
	#see KoreanCardOverlay._plan_with_template (UI 4-3-5d)
	"one_cover_paragraphs": true,
	#UI 4-3-5d (R2): see adapt_template()
	#max_bottom 280 (was 268): 04079b, 16092b, 27076b... print their last
	#line ("players lose the game.") at v 268-276
	"panel_probe": {"max_right": 240, "max_bottom": 280, "bottom_probe_width": 120},
	#dark tag under the title (MAIN SCHEME): small grey-white text at v 59-67
	#(u 51-106 on 1B; elsewhere on other stages: text_inside then refuses a
	#text cut by the region, and the tag stays in English)
	"type_tag": {"region": Rect2(36, 57, 94, 12), "ink_rows": Vector2(58, 68), "ink": "light", "text_inside": true, "edge_frame_trim": true, "adaptive_tag": true},
	#white panel left of the art. UI 4-3-5d (R2): measured on 27101b, 21098b,
	#01097b: paper u 12-218, v 70-268; the threat box cuts its bottom right
	#corner (u 226 at v 204, slanted to u 211 at v 226, then u 210-212 down
	#to v 267). The region was u 17-187, v 80-200 (01097b's short text): the
	#line ends ("om this", 21098b) and the defeat line under it (27101b,
	#v 245-262) stayed in English. The threat box touches the region's
	#border: frame (never covered, frame_components); the Korean lines stop
	#at u 206, left of it
	"text_box": {"region": Rect2(17, 78, 201, 190), "ink_columns": Vector2(19, 216), "ink": "dark", "paragraph_gap_rows": 12,
			"frame_components": true, "frame_scan_left": 8, "frame_scan_bottom": 272, "source_avoid_frame": true, "source_mirror": true, "frame_interior_guard": 60,
					"outside_text_check": {"below_to": 262, "below_width": 100}},
	"type_style": TYPE_STYLE,
	"traits_style": TRAITS_STYLE,
	"ability_style": {"size": 14.0, "min_size": 10.0, "line_height": 1.15, "left": 21, "right": 206, "color": Color("1e1d1b"), "paragraph_gap": 0.35},
	"flavor_style": {"size": 11.0, "min_size": 8.5, "line_height": 1.2, "left": 21, "right": 206, "color": Color("3c3a38"), "gap": 6},
	#the region before UI 4-3-5d (see KoreanCardOverlay.compute_plan)
	"text_box_fallback": {"region": Rect2(17, 80, 170, 120), "ink_columns": Vector2(19, 185), "ink": "dark", "paragraph_gap_rows": 12,
			"outside_text_check": {"below_to": 262, "below_width": 100}},
	"ability_style_fallback": {"size": 14.0, "min_size": 10.0, "line_height": 1.15, "left": 21, "right": 184, "color": Color("1e1d1b"), "paragraph_gap": 0.35},
	"flavor_style_fallback": {"size": 11.0, "min_size": 8.5, "line_height": 1.2, "left": 21, "right": 184, "color": Color("3c3a38"), "gap": 6},
}

#side schemes (rotated, like main schemes), measured on Breakin' & Takin'
#and Bomb Scare: panel right of the art (u 200-405), the title, SIDE SCHEME
#tag, threat value and boost icons outside it. In the panel: flavor, rules
#text, then the scheme icon picture (hazard, acceleration... 33+ rows of ink
#without a gap: "graphic") and, on some cards only, the icon's reminder text
#under it (01107, 01109: yes; 01126, 01128, 01156, 01166: nothing under the
#picture). The picture is never covered: the text above it and under it are
#laid out in separate blocks (split_at_graphic, see
#KoreanCardOverlay._plan_split_box())
const SIDE_SCHEME_TEMPLATE := {
	"rotated": true,
	"keep_english": ["name"],
	"flavor_first": true,
	#SIDE SCHEME: grey-white text at u 204-257, v 57-66, on a dark band that
	#goes right to u ~300; its left end changes with the art (u ~189-200:
	#art, the slanted frame or a glint; measured on 01107, 01109, 01126,
	#01128, 01156, 01166). The band is found in the region (dark_band): rows
	#53-56 and 67-68, above and under the text, are dark only on the band
	"type_tag": {"region": Rect2(150, 52, 140, 16), "ink_rows": Vector2(56, 66), "ink": "light", "text_inside": true,
			"dark_band": {"margin_rows": [Vector2(53, 56), Vector2(67, 68)], "adaptive_rows": true, "right_slack": 24,
					#"SIDE SCHEME" is printed at u 204-257 on every side scheme
					"expect_text": Vector2(208, 254)}},
	#lines of a paragraph are at most 8 rows apart, paragraphs 12+
	#the panel's left frame line (u 204-205) shows near its bottom: the rows
	#repeated over the text must be clean over the whole width
	"text_box": {"region": Rect2(202, 80, 202, 182), "ink_columns": Vector2(206, 400), "ink": "dark",
			"paragraph_gap_rows": 10, "graphic_min_rows": 20, "source_full_width": true,
			#UI 4-3-5d: the printed line before a boost ability (<hr /> in
			#the card data: 21068 v 213, 27143 v 127) is looked for: never
			#text, never covered (20 side schemes had it unseen: 0 found)
			"rule_lines": true,
			#the frame is slanted (u ~199 at the top, ~191 at the bottom): the
			#reminder under the picture starts at u 199-201
			"below_graphic_left": 196,
			#lines low in the box start left of the region (see slant_check_left)
			"slant_check_left": 194, "slant_cover": true,
			#ink touching the scanned area's border is frame, not text: the
			#dark corner at the threat value (u 196-206, v 252-261 on every
			#side scheme), bottom cracks, art reaching into the panel (a gun
			#on 01126, a fist on 01166). Measured on 01107, 01109, 01126,
			#01128, 01156, 01166
			"frame_components": true,
			#the panel goes down to v ~264, the frame's bottom band starts at
			#v 265-267 (all six): the frame scan ends in the band, so a letter
			#at the bottom of the panel (01109: "phase" down to v 261) is not
			#taken for frame. The region (text, background rows) is unchanged
			"frame_scan_bottom": 267,
			#a line of text is 9+ rows (one line of flavor); lower groups of
			#ink are pieces of cracks (01156: u 395-399, v 260-261)
			"min_text_rows": 5,
			#01166: only v 246-250 free under the picture (a darker strip)
			"min_source_rows": 8},
	"split_at_graphic": true,
	"type_style": TYPE_STYLE,
	"traits_style": TRAITS_STYLE,
	"ability_style": {"size": 14.0, "min_size": 10.0, "line_height": 1.15, "left": 208, "right": 398, "color": Color("1e1d1b"), "paragraph_gap": 0.35},
	"flavor_style": {"size": 11.0, "min_size": 8.5, "line_height": 1.2, "left": 208, "right": 398, "color": Color("3c3a38"), "gap": 6},
}

#resources, measured on The Power of Justice (justice) and Energy, Genius,
#Strength (basic): the art fills the top, the title band is low (white, y
#239-263, text y 247-262; dark slanted left end at x 11-14, shaded right
#end), the RESOURCE tag under it (dark, x 15-98, y 278-289), then the text
#box (y 290-391; its top rows, under the tag, are shaded). The printed
#resource icons (bottom left, from y ~365 on basic resources) reach into
#the box: frame_components keeps them (never covered, the Korean text stops
#above them). The aspect name (JUSTICE, BASIC) is in the footer: as printed
const RESOURCE_TEMPLATE := {
	#the title letters go down to y 263 (the band ends at y 264)
	"title": {"region": Rect2(30, 241, 236, 24), "ink_rows": Vector2(245, 264), "ink": "dark", "source_uniform": true},
	#the tag is solid dark from x ~28 to ~88 only (halftone dots at both
	#ends, which must not be stretched over the text)
	"type_tag": {"region": Rect2(28, 278, 61, 11), "ink_rows": Vector2(279, 288), "ink": "light", "text_inside": true},
	#the region ends 2 rows under the last text row (y 366 at most): the
	#box's rounded bottom corners are left out (never covered). On the red
	#(aggression) frame the border lines of the bottom left corner are dark
	#and curve from x ~20 (y 367) to x ~36 (y 386): in the region they were
	#taken for text
	"text_box": {"region": Rect2(20, 303, 246, 66), "ink_columns": Vector2(22, 264), "ink": "dark",
			"frame_components": true, "source_full_width": true,
			#descenders of the last line (g, y) go down to y 370, under the
			#region: the frame scan goes down to y 374, so they are not taken
			#for frame (never covered) and the cover reaches them
			"frame_scan_bottom": 374},
	"name_style": NAME_STYLE,
	"type_style": TYPE_STYLE,
	"traits_style": TRAITS_STYLE,
	"ability_style": {"size": 14.0, "min_size": 10.0, "line_height": 1.15, "left": 26, "right": 262, "color": Color("1e1d1b"), "paragraph_gap": 0.35},
	"flavor_style": {"size": 11.0, "min_size": 8.5, "line_height": 1.2, "left": 26, "right": 262, "color": Color("3c3a38"), "gap": 6},
}

#UI 4-3-4b: environments, measured on Ultron Drones (core, orange frame), The
#Savage Land (aoa, blue), Mind Stone (mts), Mystic Incursion (fne), Badoon
#Ship (gmw, green), Flying Upgrade (aos): the same layout in every frame
#colour. Title band at the top (kept in English: encounter card), the
#ENVIRONMENT tag under it (dark, text x 13-70, y 45-52: the villain /
#treachery tag), the art, then a box framed in the set's colour: inner
#light area x ~14-286, y ~238-390; traits centered on its first line (6-8
#rows above the text), rules text, flavor last. The footer (set name and
#number, dark bar from y ~392) and the boost icons (bottom right, from y
#~382) are frame: they touch the scanned area's border (frame_components:
#never covered, never taken for text). Some environments have a scheme
#icon picture under their text (Mystic Incursion: hazard): split_at_graphic,
#as on side schemes
const ENVIRONMENT_TEMPLATE := {
	"keep_english": ["name"],
	#(from x 9: the newer frames have a light border at the card's edge;
	#their tag is ~2 rows higher, with a white line under it from y ~52:
	#text y ~41-49 on Flying Upgrade, 43-52 on Ultron Drones, 45-53 on Dense
	#Forest (trors). Text looked for on rows 45-49, common to all three)
	"type_tag": {"region": Rect2(9, 40, 72, 15), "ink_rows": Vector2(45, 49), "ink": "light", "text_inside": true},
	#text from x ~20 (bold italic letters; the box's frame lines end at x
	#12-17) to x ~276; the frame's cracks reach into the box at the right
	#(x ~262-275, next to the text on 16063: frame_text_gap)
	"text_box": {"region": Rect2(13, 242, 268, 148), "ink_columns": Vector2(15, 279), "ink": "dark",
			"first_paragraph_gap_rows": 3, "frame_components": true, "frame_scan_bottom": 396,
			"source_full_width": true, "rule_lines": true, "graphic_min_rows": 20, "min_text_rows": 5,
			"frame_text_gap": 1},
	"split_at_graphic": true,
	"type_style": TYPE_STYLE,
	"traits_style": TRAITS_STYLE,
	#(to x 271: the newer frames' box is narrower, its right border line
	#from x ~273: Flying Upgrade, aos)
	"ability_style": {"size": 14.0, "min_size": 10.0, "line_height": 1.15, "left": 22, "right": 271, "color": Color("1e1d1b"), "paragraph_gap": 0.35},
	"flavor_style": {"size": 11.0, "min_size": 8.5, "line_height": 1.2, "left": 22, "right": 271, "color": Color("3c3a38"), "gap": 6},
}

#UI 4-3-4b: leaders (Civil War: Iron Man, Captain Marvel...), measured on
#Iron Man (56059): the environment frame with the SCH / ATK badges on the
#left of the art and the stage box at the top right (out of the regions).
#Name kept in English (a character), LEADER tag as on environments, box
#y ~240-380 (the footer with HIT POINTS starts at y ~381 at the left: frame)
const LEADER_TEMPLATE := {
	"keep_english": ["name"],
	"type_tag": {"region": Rect2(9, 40, 72, 15), "ink_rows": Vector2(45, 49), "ink": "light", "text_inside": true},
	"text_box": {"region": Rect2(13, 242, 268, 146), "ink_columns": Vector2(15, 279), "ink": "dark",
			"first_paragraph_gap_rows": 3, "frame_components": true, "frame_scan_bottom": 394,
			"source_full_width": true, "rule_lines": true, "min_text_rows": 5},
	"type_style": TYPE_STYLE,
	"traits_style": TRAITS_STYLE,
	#(to x 271: the newer frames' box is narrower, its right border line
	#from x ~273: Flying Upgrade, aos)
	"ability_style": {"size": 14.0, "min_size": 10.0, "line_height": 1.15, "left": 22, "right": 271, "color": Color("1e1d1b"), "paragraph_gap": 0.35},
	"flavor_style": {"size": 11.0, "min_size": 8.5, "line_height": 1.2, "left": 22, "right": 271, "color": Color("3c3a38"), "gap": 6},
}

#UI 4-3-4b: evidence (Age of Stark: Means, Motive, Opportunity), measured on
#Medical Records, Money, Security Clearance: title right aligned at the top
#(kept in English: encounter card), the tag "EVIDENCE - MEANS" right aligned
#on a dark band (band from x ~155, text x ~212-292, y 46-53), a picture, the
#box (light, x ~14-290, y ~240-392; the footer bar at its bottom left is
#frame)
const EVIDENCE_TEMPLATE := {
	"keep_english": ["name"],
	#(a white line runs under the band from y ~54: not in the ink rows)
	#(the band goes to the card's right edge: "EVIDENCE - MOTIVE" ends at x
	#~297, at the region's end: no text_inside, nothing can follow outside)
	"type_tag": {"region": Rect2(162, 41, 137, 12), "ink_rows": Vector2(42, 52), "ink": "light"},
	#the box's right border: light line at x ~280, dark blue from x ~283
	"text_box": {"region": Rect2(14, 244, 266, 146), "ink_columns": Vector2(16, 278), "ink": "dark",
			"frame_components": true, "frame_scan_bottom": 396, "source_full_width": true, "min_text_rows": 5},
	"type_style": {"size": 10.0, "min_size": 7.0, "color": Color("f4f2f0"), "max_width": 128, "align": "right"},
	"traits_style": TRAITS_STYLE,
	"ability_style": {"size": 14.0, "min_size": 10.0, "line_height": 1.15, "left": 24, "right": 276, "color": Color("1e1d1b"), "paragraph_gap": 0.35},
	"flavor_style": {"size": 11.0, "min_size": 8.5, "line_height": 1.2, "left": 24, "right": 276, "color": Color("3c3a38"), "gap": 6},
}

#UI 4-3-4b: player side schemes (rotated, like side schemes: LANDSCAPE_UNITS
#as the card is read), measured on Lock and Load (next_evol), Superpower
#Training (fne), Assemble the Team (next_evol, campaign): white title band
#u ~120-358, v ~18-45 (text v ~24-42; unique star at u ~129, before the
#name) - a player card: the title is translated (localization policy) -,
#the PLAYER SIDE SCHEME tag under it (dark band u ~200-315, text u
#~205-289, v 55-64), the threat box at the top right, the art on the left,
#the panel right of it (u ~204-406, v ~70-280; its slanted frame line on
#the left; the footer with the threat value and aspect at its bottom left:
#frame). In the panel: rules text and flavor, the flavor printed first on
#some cards (Superpower Training) and last on others (Lock and Load): the
#Korean text keeps the standard order (rules, then flavor) - noted for
#review in docs/CARD_IMAGE_GENERATION_PLAN.md
const PLAYER_SIDE_SCHEME_TEMPLATE := {
	"rotated": true,
	#(the band's red bottom border from v ~43: not in the ink rows)
	"title": {"region": Rect2(122, 19, 234, 25), "ink_rows": Vector2(22, 42), "ink": "dark", "unique_marker": true, "marker_ink_rows": true},
	"type_tag": {"region": Rect2(200, 53, 113, 14), "ink_rows": Vector2(54, 66), "ink": "light", "text_inside": true},
	#the panel's frame line is slanted (u ~195-200 at the top, ~197-199
	#lower), and so is the text: its lines start at u ~205 at the top, u
	#~202 lower (Superpower Training). Scanned from u 200: the frame line
	#stays out of the scan, no letter touches its border
	"text_box": {"region": Rect2(199, 72, 205, 190), "ink_columns": Vector2(200, 402), "ink": "dark",
			"paragraph_gap_rows": 7, "frame_components": true, "source_full_width": true, "min_text_rows": 5},
	"name_style": {"size": 18.5, "min_size": 12.0, "color": Color("3a3637"), "max_width": 225},
	"type_style": TYPE_STYLE,
	"traits_style": TRAITS_STYLE,
	"ability_style": {"size": 14.0, "min_size": 10.0, "line_height": 1.15, "left": 206, "right": 400, "color": Color("1e1d1b"), "paragraph_gap": 0.35},
	"flavor_style": {"size": 11.0, "min_size": 8.5, "line_height": 1.2, "left": 206, "right": 400, "color": Color("3c3a38"), "gap": 6},
}

const TEMPLATES := {
	#measured on the core set event cards (hero, justice, basic aspects):
	#same frame for all of them, only the text inside changes
	"event": {
		#white title band (from its slanted left end); the English name is
		#centered in it, long names start at the left end (Great Responsibility)
		"title": {"region": Rect2(62, 15, 236, 21), "ink_rows": Vector2(17, 34), "ink": "dark"},
		"type_tag": TYPE_TAG,
		#text box: traits, ability text and flavor, top to bottom
		#a long flavor goes down to y ~371 with its descenders (Legal
		#Practice, Split Personality): the region goes down to y 375 (rows
		#372-376 are empty), the hero icon reaching into the box at the
		#bottom right is frame (frame_components, looked for from y 356 only:
		#never covered, never taken for text)
		#keep_out: the hero icon over the box's bottom right corner (Captain
		#Marvel's thin star lines start at x 256, y 363; She-Hulk's at y
		#370; no text there): never text, never covered
		"text_box": {"region": Rect2(22, 254, 268, 122), "ink_columns": Vector2(26, 286), "ink": "dark",
				"frame_components": true, "frame_scan_top": 356, "keep_out": [Rect2(254, 362, 36, 14)],
				#UI 4-3-5d: last-line letters at the scan's left column or
				#bottom row were taken for frame (32 events "touch")
				"frame_outside_check": true},
		"name_style": NAME_STYLE,
		"type_style": TYPE_STYLE,
		"traits_style": TRAITS_STYLE,
		"ability_style": ABILITY_STYLE,
		"flavor_style": FLAVOR_STYLE,
	},
	#measured on Nick Fury, Black Cat: stats (THW/ATK) on the left side, out of
	#the regions; the health badge overlaps the top right of the text box
	"ally": {
		#the band darkens from x ~268 (shadow, then a dark frame at x 283):
		#the region stops at x 265 so that its clean part, stretched over the
		#text, stays white. Unique allies have a printed star before the
		#name, moved next to the Korean name
		"title": {"region": Rect2(62, 15, 204, 21), "ink_rows": Vector2(17, 34), "ink": "dark", "unique_marker": true, "source_uniform": true},
		#allies with a subname (Black Cat / FELICIA HARDY): the name is printed
		#higher (y 16-31) and the subname under it (y 34-39, kept in English:
		#see KEEP_ENGLISH), both in the band
		"title_with_subname": {"region": Rect2(62, 12, 204, 21), "ink_rows": Vector2(14, 32), "ink": "dark", "unique_marker": true, "source_uniform": true},
		"type_tag": TYPE_TAG,
		#text goes lower than on events (down to y 375: region ends at 377)
		"text_box": {"region": Rect2(22, 254, 256, 123), "ink_columns": Vector2(26, 274), "ink": "dark",
				#health badge (measured x 226-268, y 232-268)
				"keep_out": [Rect2(222, 228, 50, 42)]},
		"name_style": NAME_STYLE,
		"type_style": TYPE_STYLE,
		"traits_style": TRAITS_STYLE,
		"ability_style": {"size": 14.0, "min_size": 10.0, "line_height": 1.15, "left": 27, "right": 272, "color": Color("1e1d1b"), "paragraph_gap": 0.35},
		"flavor_style": {"size": 11.0, "min_size": 8.5, "line_height": 1.2, "left": 29, "right": 272, "color": Color("3c3a38"), "gap": 6},
	},
	#measured on Avengers Mansion, Helicarrier: event frame, but the title band
	#darkens from x ~268 like on allies. A long title goes to x 272
	#(Superhuman Law Division; the band's slanted end is at x 277+): the
	#title region goes to x 275. Unique supports (Stark Tower) have the
	#printed star before the name, moved next to the Korean name like on
	#allies (unique cards only)
	"support": {
		"title": {"region": Rect2(62, 15, 214, 21), "ink_rows": Vector2(17, 34), "ink": "dark", "source_uniform": true, "unique_marker": true, "marker_min_gap": 2},
		"type_tag": TYPE_TAG,
		"text_box": {"region": Rect2(22, 254, 256, 123), "ink_columns": Vector2(26, 274), "ink": "dark"},
		"name_style": NAME_STYLE,
		"type_style": TYPE_STYLE,
		"traits_style": TRAITS_STYLE,
		"ability_style": {"size": 14.0, "min_size": 10.0, "line_height": 1.15, "left": 27, "right": 272, "color": Color("1e1d1b"), "paragraph_gap": 0.35},
		"flavor_style": {"size": 11.0, "min_size": 8.5, "line_height": 1.2, "left": 29, "right": 272, "color": Color("3c3a38"), "gap": 6},
	},
	#measured on Web-Shooter, Spider-Tracer: the name is printed vertically
	#(reading upwards) in a white band on the left, ending at the same height
	#for every card; the text box starts right of that band
	"upgrade": {
		#unique upgrades (Arc Reactor, Mark V Armor...) have the printed star
		#at the bottom of the name (its start, reading upwards): kept as
		#printed under the Korean name (unique cards only)
		"title": {"region": Rect2(8, 88, 26, 228), "ink_columns": Vector2(12, 32), "ink": "dark", "orientation": "vertical", "align": "end", "unique_marker": true},
		#the UPGRADE tag is higher than on the other frames (black y 48-63,
		#text y 52-59, white border line at y 46)
		"type_tag": {"region": Rect2(2, 49, 64, 13), "ink": "light", "adaptive_tag": true, "adaptive_window": Vector2(10, 8)},
		#ink from x 48 and down to y 371: below, the box's rounded corners
		#(text ends at y 371 on Web-Shooter). A long text goes down to y ~379
		#(Energy Daggers): the region goes down to y 385 (the footer band
		#starts at y 388), the box's rounded bottom and the hero icon there
		#are frame (frame_components, looked for from y 356 only: never
		#covered, never taken for text). keep_out: the hero icon over the
		#box's bottom right corner (x 256+, from y 370 on every upgrade
		#measured; no text there)
		"text_box": {"region": Rect2(38, 254, 240, 132), "ink_columns": Vector2(48, 274), "ink": "dark",
				"frame_components": true, "frame_scan_top": 356, "keep_out": [Rect2(254, 369, 24, 18)],
				#UI 4-3-5d: see event (29 upgrades "touch"), left/right only
				"frame_outside_check": "sides"},
		"name_style": {"size": 15.0, "min_size": 10.0, "color": Color("3a3637"), "max_width": 220},
		"type_style": TYPE_STYLE,
		"traits_style": TRAITS_STYLE,
		"ability_style": {"size": 14.0, "min_size": 10.0, "line_height": 1.15, "left": 45, "right": 272, "color": Color("1e1d1b"), "paragraph_gap": 0.35},
		"flavor_style": {"size": 11.0, "min_size": 8.5, "line_height": 1.2, "left": 47, "right": 272, "color": Color("3c3a38"), "gap": 6},
	},
	"hero": IDENTITY_TEMPLATE,
	"alter_ego": IDENTITY_TEMPLATE,
	"villain": ENCOUNTER_TEMPLATE,
	"minion": ENCOUNTER_TEMPLATE,
	"main_scheme": MAIN_SCHEME_TEMPLATE,
	"side_scheme": SIDE_SCHEME_TEMPLATE,
	"treachery": TREACHERY_TEMPLATE,
	#obligations (hero encounter cards), checked on Eviction Notice: the
	#treachery frame (name, OBLIGATION tag under it, art, white text box
	#from y 241, footer and boost icons from y 392)
	"obligation": OBLIGATION_TEMPLATE,
	"attachment": ATTACHMENT_TEMPLATE,
	"resource": RESOURCE_TEMPLATE,
	#UI 4-3-4b
	"environment": ENVIRONMENT_TEMPLATE,
	"leader": LEADER_TEMPLATE,
	"player_side_scheme": PLAYER_SIDE_SCHEME_TEMPLATE,
	"evidence_means": EVIDENCE_TEMPLATE,
	"evidence_motive": EVIDENCE_TEMPLATE,
	"evidence_opportunity": EVIDENCE_TEMPLATE,
}

#per card exceptions: same keys as a template, merged over it
#UI 4-3-5d: the 2026 identity frame (60001a, 60037a: Daredevil). Measured
#(portrait units): no grey traits strip, the traits on the white panel (v
#266-274, centered), a dotted rule at v 259-260 above them; the text from u 28
#down to v 375, to u 268 on its last line; the hero icon over the bottom
#right corner from u ~264-272 (v 360+), lower and more to the right than on
#IDENTITY_TEMPLATE (whose keep_out u 250+ kept the last English word)
const IDENTITY_2026_TRAITS := {"region": Rect2(30, 264, 236, 13), "ink_rows": Vector2(265, 277), "ink": "dark", "source_uniform": true}

#UI 4-3-5d: attachments whose dark type band is ~2 units further left (its
#light frame line at u 56-58 instead of 59-60: 21082, 27059): the line ran
#down the whole tag region (all of it taken for text reaching the border).
#Their tag region stops before the line (u 44-55; ATTACHMENT at u 46-52)
const ATTACHMENT_TAG_LEFT := {"region": Rect2(44, 114, 12, 84), "ink_columns": Vector2(45, 54), "ink": "light",
		"orientation": "vertical", "text_inside": true}
#(measured per card: the band's vertical light line at u 58-60 (_LOW), at
#u 62-64 (_WIDE: 50144, 50145, 60070, 50183b), at u 64 (_WIDER: 50170), at
#u 56 (_FAR: 21153); the slanted line above crosses the region to v ~116:
#these regions start at v 120, ATTACHMENT is printed from v ~138)
const ATTACHMENT_TAG_LOW := {"region": Rect2(44, 120, 12, 79), "ink_columns": Vector2(45, 54), "ink": "light",
		"orientation": "vertical", "text_inside": true}
const ATTACHMENT_TAG_WIDE := {"region": Rect2(45, 120, 15, 76), "ink_columns": Vector2(46, 58), "ink": "light",
		"orientation": "vertical", "text_inside": true}
const ATTACHMENT_TAG_WIDER := {"region": Rect2(44, 120, 18, 79), "ink_columns": Vector2(45, 60), "ink": "light",
		"orientation": "vertical", "text_inside": true}
const ATTACHMENT_TAG_FAR := {"region": Rect2(40, 120, 14, 78), "ink_columns": Vector2(41, 52), "ink": "light",
		"orientation": "vertical", "text_inside": true}

const CARD_OVERRIDES := {
	#UI 4-3-5d (R21): the hero icon's tip at the text box's bottom right
	#corner (u 266-275, v 371-378) was taken for a flavor line: its cover
	#painted the corner's shade white. Kept out on this card only (on the
	#ally template: 249 approved allies changed, 7 refused)
	"01002": {"text_box_patch": {"keep_out": [Rect2(222, 228, 50, 42), Rect2(266, 371, 10, 8)]}},
	#P10 (12): main schemes whose last line is printed under the region
	#(27100b "Continue that activation." v 262-271, 27116a "it aside."
	#v 263-272, measured on the card): the region and its frame scan go 6
	#rows further down, on these cards only
	#P10: 40154 (printed as a treachery, see CARD_PRINTED_TYPES): its tag
	#TREACHERY at u 8-56, v 47-55 on the dark band (v 41-58), the band's
	#slanted white end at u 78-82 (measured on the card)
	"40154": {"type_tag_patch": {"region": Rect2(2, 43, 70, 14), "ink_rows": Vector2(46, 56)}},
	"27100b": {"text_box_patch": {"region": Rect2(17, 78, 201, 196), "frame_scan_bottom": 278, "outside_text_check": {"below_to": 268, "below_width": 100}}},
	"27116a": {"text_box_patch": {"region": Rect2(17, 80, 201, 194), "frame_scan_bottom": 278, "outside_text_check": {"below_to": 268, "below_width": 100}}},
	#UI 4-3-5d: text boxes nearly full of text (villains, environments,
	#identities...): no 4+ text-free rows with their margins were found.
	#Rows clean over the text columns (9+), measured per card, 2 rows margin
	"16093": {"text_box_patch": {"source_rows": Vector2(303, 309)}},
	"27062": {"text_box_patch": {"source_rows": Vector2(259, 266)}},
	"27063": {"text_box_patch": {"source_rows": Vector2(260, 266)}},
	"27065": {"text_box_patch": {"source_rows": Vector2(319, 325)}},
	"27085": {"text_box_patch": {"source_rows": Vector2(260, 266)}},
	"27114": {"text_box_patch": {"source_rows": Vector2(259, 266)}},
	"27117b": {"text_box_patch": {"source_rows": Vector2(378, 383)}},
	"27118b": {"text_box_patch": {"source_rows": Vector2(378, 383)}},
	"27119b": {"text_box_patch": {"source_rows": Vector2(378, 382)}},
	"27174b": {"text_box_patch": {"source_rows": Vector2(381, 387)}},
	"28001b": {"text_box_patch": {"source_rows": Vector2(377, 383)}},
	"31031": {"text_box_patch": {"source_rows": Vector2(257, 265)}},
	"32086": {"text_box_patch": {"source_rows": Vector2(259, 266)}},
	"36001a": {"text_box_patch": {"source_rows": Vector2(378, 383)}},
	"37001b": {"text_box_patch": {"source_rows": Vector2(373, 381)}},
	"40001b": {"text_box_patch": {"source_rows": Vector2(369, 376)}},
	"45001a": {"text_box_patch": {"source_rows": Vector2(378, 383)}},
	"50001b": {"text_box_patch": {"source_rows": Vector2(371, 382)}},
	"60126": {"text_box_patch": {"source_rows": Vector2(260, 266)}},
	"60163a": {"text_box_patch": {"source_rows": Vector2(301, 307)}},
	"60171": {"text_box_patch": {"source_rows": Vector2(261, 266)}},
	"60206b": {"text_box_patch": {"source_rows": Vector2(347, 356)}},
	"60208b": {"text_box_patch": {"source_rows": Vector2(353, 359)}},
	#UI 4-3-5d: side schemes whose panel border (slanted, u ~191-199) is dark
	#on every row of the background check: no text-free rows were found.
	#The rows repeated over the text are measured per card (rows clean over
	#u 200-396, 2 rows margin; source_rows, see 01046)
	"04144": {"text_box_patch": {"source_rows": Vector2(114, 120)}},
	"15024": {"text_box_patch": {"source_rows": Vector2(184, 248)}},
	"16066": {"text_box_patch": {"source_rows": Vector2(174, 200)}},
	"16068": {"text_box_patch": {"source_rows": Vector2(175, 202)}},
	"16069": {"text_box_patch": {"source_rows": Vector2(204, 250)}},
	"16111": {"text_box_patch": {"source_rows": Vector2(82, 119)}},
	"16113": {"text_box_patch": {"source_rows": Vector2(131, 136)}},
	"16128": {"text_box_patch": {"source_rows": Vector2(176, 199)}},
	"16130": {"text_box_patch": {"source_rows": Vector2(192, 214)}},
	"16178a": {"text_box_patch": {"source_rows": Vector2(221, 252)}},
	"16179a": {"text_box_patch": {"source_rows": Vector2(179, 249)}},
	"16179b": {"text_box_patch": {"source_rows": Vector2(194, 220)}},
	"16180a": {"text_box_patch": {"source_rows": Vector2(168, 251)}},
	"16180b": {"text_box_patch": {"source_rows": Vector2(167, 192)}},
	"16182a": {"text_box_patch": {"source_rows": Vector2(192, 251)}},
	"17025": {"text_box_patch": {"source_rows": Vector2(186, 211)}},
	"20024": {"text_box_patch": {"source_rows": Vector2(187, 210)}},
	"21084": {"text_box_patch": {"source_rows": Vector2(196, 206)}},
	"21141": {"text_box_patch": {"source_rows": Vector2(186, 197)}},
	"21166": {"text_box_patch": {"source_rows": Vector2(200, 213)}},
	"25030": {"text_box_patch": {"source_rows": Vector2(242, 251)}},
	"27069": {"text_box_patch": {"source_rows": Vector2(217, 251)}},
	"27080": {"text_box_patch": {"source_rows": Vector2(145, 170)}},
	"27081": {"text_box_patch": {"source_rows": Vector2(146, 172)}},
	"27107": {"text_box_patch": {"source_rows": Vector2(231, 251)}},
	"27124": {"text_box_patch": {"source_rows": Vector2(150, 174)}},
	"27125": {"text_box_patch": {"source_rows": Vector2(190, 207)}},
	"27133": {"text_box_patch": {"source_rows": Vector2(199, 215)}},
	"27140": {"text_box_patch": {"source_rows": Vector2(234, 253)}},
	"27180": {"text_box_patch": {"source_rows": Vector2(223, 249)}},
	"40168a": {"text_box_patch": {"source_rows": Vector2(96, 101)}},
	"21082": {"type_tag": ATTACHMENT_TAG_LEFT},
	"21083": {"type_tag": ATTACHMENT_TAG_LEFT},
	"21148": {"type_tag": ATTACHMENT_TAG_LEFT},
	"21153": {"type_tag": ATTACHMENT_TAG_FAR},
	"21158": {"type_tag": ATTACHMENT_TAG_LEFT},
	"21179": {"type_tag": ATTACHMENT_TAG_LEFT},
	"27028": {"type_tag": ATTACHMENT_TAG_LEFT},
	"27059": {"type_tag": ATTACHMENT_TAG_LOW},
	"27066": {"type_tag": ATTACHMENT_TAG_FAR},
	"27150": {"type_tag": ATTACHMENT_TAG_LEFT},
	"27151": {"type_tag": ATTACHMENT_TAG_LEFT},
	"27153": {"type_tag": ATTACHMENT_TAG_LEFT},
	"27166": {"type_tag": ATTACHMENT_TAG_LOW},
	"27170": {"type_tag": ATTACHMENT_TAG_LEFT},
	"40090": {"type_tag": ATTACHMENT_TAG_LEFT},
	"40107": {"type_tag": ATTACHMENT_TAG_LEFT},
	"40156": {"type_tag": ATTACHMENT_TAG_LEFT},
	"40169": {"type_tag": ATTACHMENT_TAG_LEFT},
	"50144": {"type_tag": ATTACHMENT_TAG_WIDE},
	"50145": {"type_tag": ATTACHMENT_TAG_WIDE},
	"50170": {"type_tag": ATTACHMENT_TAG_WIDER},
	"50183b": {"type_tag": ATTACHMENT_TAG_WIDE},
	"60035": {"type_tag": ATTACHMENT_TAG_LEFT},
	"60070": {"type_tag": ATTACHMENT_TAG_WIDE},
	"60001a": {"traits": IDENTITY_2026_TRAITS,
			"text_box": {"region": Rect2(22, 279, 248, 104), "ink_columns": Vector2(26, 270), "ink": "dark",
					"keep_out": [Rect2(271, 362, 12, 12), Rect2(263, 374, 20, 12)]}},
	#Echo: one paragraph of seven lines 3-4 rows apart: the only rows long
	#enough to stretch are above the text (v 277-284, under the traits)
	"60037a": {"traits": IDENTITY_2026_TRAITS,
			#(measured clean: v 278-283, no ink nor rays from u 22 to 270)
			"text_box": {"region": Rect2(22, 277, 248, 106), "ink_columns": Vector2(26, 270), "ink": "dark", "source_rows": Vector2(278, 283),
					"keep_out": [Rect2(265, 360, 18, 14), Rect2(259, 374, 24, 12)]}},
	#UI 4-3-5d (R16): Archangel (42001c), Angel's other hero side, printed
	#landscape (image 419x300, stored so). Measured on its image (landscape
	#units): HERO tag light on dark, u ~372-390, v 215-220; white panel v
	#225-276, u 10-396, its traits centered (v 231-238), the text from u 60
	#(an icon at u 30-52) at v 243-260; the footer from v 278. The name stays
	#in English (identities)
	"42001c": {"landscape_image": true,
			"type_tag": {"region": Rect2(350, 213, 50, 10), "ink_rows": Vector2(214, 222), "ink": "light"},
			"traits": {"region": Rect2(60, 229, 334, 11), "ink_rows": Vector2(231, 239), "ink": "dark"},
			"text_box": {"region": Rect2(58, 240, 338, 36), "ink_columns": Vector2(60, 394), "ink": "dark", "frame_components": true},
			"ability_style": {"size": 14.0, "min_size": 10.0, "line_height": 1.15, "left": 62, "right": 392, "color": Color("1e1d1b"), "paragraph_gap": 0.35},
			"flavor_style": {"size": 11.0, "min_size": 8.5, "line_height": 1.2, "left": 62, "right": 392, "color": Color("3c3a38"), "gap": 6}},
	#The Psyche-Magnitron: its flavor and ability are printed closer together
	#(5 rows) than its lines (6-8 rows): they are found as one paragraph
	#above the scheme icon (see KoreanCardOverlay._plan_split_box)
	"01176": {"printed_flavor_merged": true},
	#UI 4-3-5a, Klaw's main schemes (Underground Distribution 1A / 1B, Secret
	#Rendezvous 2A): flavor and rules paragraphs only 10-11 rows apart (lines
	#of a paragraph: 5-6), under the template's 11 / 12 (Rhino): the whole
	#text was one paragraph. Their text is also wider than Rhino's (to u ~231
	#on 1A, ~226 on 2A, ~211 on 1B) and goes lower on 1B (last line v ~206):
	#wider / taller regions, else English was left at the right edge
	"01116a": {"text_box": {"region": Rect2(17, 80, 220, 178), "ink_columns": Vector2(19, 234), "ink": "dark", "paragraph_gap_rows": 9}},
	"01116b": {"text_box": {"region": Rect2(17, 80, 196, 134), "ink_columns": Vector2(19, 211), "ink": "dark", "paragraph_gap_rows": 9}},
	"01117a": {"text_box": {"region": Rect2(17, 80, 214, 178), "ink_columns": Vector2(19, 229), "ink": "dark", "paragraph_gap_rows": 9}},
	#UI 4-3-5a, the other Klaw / Ultron main schemes: same frame as Rhino's
	#but the text is printed wider (measured on the images, u = across the
	#landscape card, v = down): the template's ink_columns (to u 185 / 205)
	#left the ends of the English lines uncovered (found by visual review;
	#the checker can't see text outside its columns)
	"01117b": {"text_box": {"region": Rect2(17, 80, 200, 120), "ink_columns": Vector2(19, 214), "ink": "dark", "paragraph_gap_rows": 12}},
	"01137a": {"text_box": {"region": Rect2(17, 80, 210, 182), "ink_columns": Vector2(19, 224), "ink": "dark", "paragraph_gap_rows": 11}},
	"01137b": {"text_box": {"region": Rect2(17, 80, 200, 125), "ink_columns": Vector2(19, 213), "ink": "dark", "paragraph_gap_rows": 12}},
	"01138a": {"text_box": {"region": Rect2(17, 80, 198, 182), "ink_columns": Vector2(19, 213), "ink": "dark", "paragraph_gap_rows": 11}},
	#Assault on NORAD 2B: the rules text also goes down to v ~255, left of
	#the threat box (u 210+, v 198+): taller region, the box kept out
	"01138b": {"text_box": {"region": Rect2(17, 80, 200, 183), "ink_columns": Vector2(19, 214), "ink": "dark", "paragraph_gap_rows": 10,
			"keep_out": [Rect2(208, 198, 50, 90)]}},
	"01139a": {"text_box": {"region": Rect2(17, 80, 202, 182), "ink_columns": Vector2(19, 217), "ink": "dark", "paragraph_gap_rows": 11}},
	"01139b": {"text_box": {"region": Rect2(17, 80, 202, 125), "ink_columns": Vector2(19, 217), "ink": "dark", "paragraph_gap_rows": 12}},
	#UI 4-3-5a follow-up (user review), each the template's text box plus one
	#setting measured on that card's English image:
	#- 01039 Rocket Boots: the descender of the last line's "p" (u 51, v
	#  352-355) is fainter than ink: it stayed as a dot under the text
	"01039": {"text_box": {"region": Rect2(38, 254, 240, 132), "ink_columns": Vector2(48, 274), "ink": "dark",
			"frame_components": true, "frame_scan_top": 356, "keep_out": [Rect2(254, 369, 24, 18)], "cover_extra_bottom_rows": 4}},
	#- 01046 Energy Daggers: the background rows found between its two
	#  paragraphs (v 342-352) start with the descenders of "step" and
	#  "sequence" (u ~69, ~137, v 342-344): two dotted lines over the text.
	#  v 346-352 are clean (measured)
	"01046": {"text_box": {"region": Rect2(38, 254, 240, 132), "ink_columns": Vector2(48, 274), "ink": "dark",
			"frame_components": true, "frame_scan_top": 356, "keep_out": [Rect2(254, 369, 24, 18)], "source_rows": Vector2(346, 352)}},
	#- 01043a Wakanda Forever! (A): the light italic ")" ending its text
	#  (u 267-270, v 322-333) is 9 columns from the last letter, out of
	#  FAINT_REACH: it stayed at the right of the Korean text. The faint
	#  tips of the last line's descenders (v 332-334) showed as specks once
	#  the Korean text got shorter (no reminder text): 3 more rows hidden
	"01043a": {"text_box": {"region": Rect2(22, 254, 268, 122), "ink_columns": Vector2(26, 286), "ink": "dark",
			"frame_components": true, "frame_scan_top": 356, "keep_out": [Rect2(254, 362, 36, 14)], "faint_reach": 14, "cover_extra_bottom_rows": 3}},
}

static func is_enabled_card(card_id: String) -> bool:
	return is_display_approved(card_id)

#UI 4-3-4: two separate questions
#- can the card be drawn in Korean at all (generation_check(): Korean data,
#  a template; the image is checked later by analyze() / the checker). The
#  image generator makes images of these cards, for review;
#- is the card approved to be SHOWN in Korean in the game
#  (is_display_approved(): the cards of ENABLED_CARDS, verified before, and
#  the cards approved after review in APPROVAL_FILE). Only these get the live
#  overlay or their generated image in the game.
#A translated card is thus never shown before someone looked at it, and no
#card id has to be added to this script any more: reviewed cards go to the
#approval file (CardImageGenerate --approve, docs/CARD_IMAGE_GENERATOR.md).
#APPROVAL_FILE: {"format": 1, "approved": {<card id>: {"input_hash", "hashes",
#"source_md5", "scale", "renderer_version", "at", "image", "note"}}}, read once
#(Engine metadata); user://Lang/ overrides it
#(WCUtils.read_json_file_with_user_override)
const APPROVAL_FILE := "Lang/card_review_ko.json"

static func approved_cards() -> Dictionary:
	if !Engine.has_meta("korean_card_approvals"):
		var data = WCUtils.read_json_file_with_user_override(APPROVAL_FILE)
		var approved = data.get("approved", {}) if typeof(data) == TYPE_DICTIONARY else {}
		Engine.set_meta("korean_card_approvals", approved if typeof(approved) == TYPE_DICTIONARY else {})
	return Engine.get_meta("korean_card_approvals")

#the approval file is read again on next use
static func reload_approvals() -> void:
	if Engine.has_meta("korean_card_approvals"):
		Engine.remove_meta("korean_card_approvals")
	load("res://src/wc/localization/LocalizedCardImages.gd").reset_approval_states()

#UI 4-3-4b: an approval of the approval file holds only while the card's
#inputs are those reviewed (LocalizedCardImages.approval_state(): same input
#hash, English image, scale); ENABLED_CARDS are approved as before (LEGACY).
#ENABLED_CARDS is frozen: new cards are approved through the approval file
#only (never added here: that would skip the input check)
static func is_display_approved(card_id: String) -> bool:
	if card_id in ENABLED_CARDS:
		return true
	if !approved_cards().has(card_id):
		return false
	return load("res://src/wc/localization/LocalizedCardImages.gd").approval_state(card_id)["status"] == "APPROVED"

#UI 4-3-5d: the live overlay is drawn by the current renderer, not the image
#that was reviewed: only while the renderer inputs (layout, assets, code) are
#those of the approval. A legacy card (ENABLED_CARDS) always
static func is_live_overlay_approved(card_id: String) -> bool:
	if card_id in ENABLED_CARDS:
		return true
	if !is_display_approved(card_id):
		return false
	return load("res://src/wc/localization/LocalizedCardImages.gd").approval_state(card_id)["render_changed"].empty()

#cards held after review (UI 4-3-5d): never approved by a batch command
#without being taken out of this list; shown as HELD by --review.
#{"format": 1, "held": {<card id>: reason}}
const HOLD_FILE := "Lang/card_review_hold_ko.json"
static func held_cards() -> Dictionary:
	if !Engine.has_meta("korean_card_holds"):
		var data = WCUtils.read_json_file_with_user_override(HOLD_FILE) if File.new().file_exists("res://" + HOLD_FILE) or File.new().file_exists("user://" + HOLD_FILE) else {}
		var held = data.get("held", {}) if typeof(data) == TYPE_DICTIONARY else {}
		Engine.set_meta("korean_card_holds", held if typeof(held) == TYPE_DICTIONARY else {})
	return Engine.get_meta("korean_card_holds")

#"" when the card can be drawn in Korean (data and template), else why not
static func generation_check(card_id: String, type_code: String, has_korean_data: bool) -> String:
	if !has_korean_data:
		return "no Korean data"
	if !TEMPLATES.has(type_code):
		return "no template for type " + type_code
	return ""

#"" when the overlay can be used for this card in the game, else the reason
#why not. Only looks at data (translation, template, display approval): the
#image is checked later by analyze()
static func should_apply(card_id: String, type_code: String, has_korean_data: bool) -> String:
	var reason = generation_check(card_id, type_code, has_korean_data)
	if reason:
		return reason
	if ROLLOUT_MODE == "allowlist" and !is_display_approved(card_id):
		return "not approved for display (ENABLED_CARDS / " + APPROVAL_FILE + ")"
	return ""

#which variant of its type's template a card uses, from its data (frame
#structure, not card ids): "setup" for the setup side of main schemes
#(stage 1A, 2A...), "" otherwise
#UI 4-3-5d: cards measured to use a template variant other than their
#type / pack default. Attachments of other packs with the same cracks in
#the box's top right corner (u ~260-281, v ~210-240) as The Rise of Red
#Skull's: their tips were taken for text touching the frame
#P10: cards printed on another type's frame than their card data's type
#(40154 High Ground: attachment in the data, printed as a TREACHERY with
#When Revealed). The card image only: its template and the type line drawn
#are the printed ones; the card data, rules and scripts are unchanged
const CARD_PRINTED_TYPES := {
	"40154": {"type_code": "treachery", "type_name": "Treachery"},
}

const CARD_VARIANTS := {
	"16098": "cracked", "21029": "cracked", "21147": "cracked", "21171": "cracked",
	"21173": "cracked", "27078": "cracked", "27090": "cracked", "32094": "cracked",
	"32096": "cracked", "40082": "cracked", "40169": "cracked",
	"60186": "cracked",
}

static func template_variant(card_data: Dictionary) -> String:
	var code = str(card_data.get("code", card_data.get("_code", "")))
	if CARD_VARIANTS.has(code):
		return CARD_VARIANTS[code]
	if card_data.get("type_code", "") == "main_scheme":
		var stage = str(card_data.get("original_stage", card_data.get("stage", ""))).to_upper()
		if stage.ends_with("A"):
			return "setup"
	#UI 4-3-4b: the attachments of The Rise of Red Skull have their own frame
	#(see ATTACHMENT_TEMPLATE)
	if card_data.get("type_code", "") == "attachment" and card_data.get("pack_code", "") == "trors":
		return "cracked"
	return ""

static func get_template(card_id: String, type_code: String, variant := "") -> Dictionary:
	type_code = CARD_PRINTED_TYPES.get(card_id, {}).get("type_code", type_code)
	if !TEMPLATES.has(type_code):
		return {}
	var template = TEMPLATES[type_code].duplicate(true)
	var variants = template.get("variants", {})
	template.erase("variants")
	for key in variants.get(variant, {}):
		template[key] = variants[variant][key]
	for key in CARD_OVERRIDES.get(card_id, {}):
		#UI 4-3-5d: "<part>_patch" (e.g. text_box_patch): only these keys
		#of the part are changed (measured per card: source_rows, keep_out,
		#region...), the rest of the template's part is kept
		if key.ends_with("_patch"):
			var part = key.trim_suffix("_patch")
			if template.get(part, null) is Dictionary:
				var patched = template[part].duplicate(true)
				for k in CARD_OVERRIDES[card_id][key]:
					patched[k] = CARD_OVERRIDES[card_id][key][k]
				template[part] = patched
			continue
		template[key] = CARD_OVERRIDES[card_id][key]
	return template

#measures the English text on the card image: one entry per part (title,
#type_tag, traits, text_box; title and traits only when the template has
#them). A part that can't be measured safely holds
#{"error": reason} instead: the overlay then keeps the English for it.
#An image that doesn't fit at all gives {"error": reason}.
#Results are cached per card and texture size (Engine metadata: GDScript 3
#has no static variables)
#UI 4-3-5d (R16): the card units of a template's images: LANDSCAPE_UNITS for
#cards printed landscape and stored so (landscape_image: 42001c, Archangel),
#else CARD_UNITS (rotated templates: stored portrait, see _card_rect)
static func units_for(template: Dictionary) -> Vector2:
	return LANDSCAPE_UNITS if template.get("landscape_image", false) else CARD_UNITS

static func analyze(card_id: String, texture: Texture, template: Dictionary, has_subname := false) -> Dictionary:
	if !texture or !template:
		return {"error": "no texture or template"}
	var size = texture.get_size()
	var units = units_for(template)
	if abs(size.x / size.y - units.x / units.y) > MAX_ASPECT_DIFFERENCE:
		return {"error": "image aspect ratio %s (another image server?)" % str(size)}
	if !Engine.has_meta("korean_card_layout_cache"):
		Engine.set_meta("korean_card_layout_cache", {})
	var cache: Dictionary = Engine.get_meta("korean_card_layout_cache")
	var rotated = template.get("rotated", false)
	#the template is part of the key (variants of a type's template)
	var key = card_id + "_" + str(size) + ("_sub" if has_subname else "") + "_" + str(template.hash())
	if cache.has(key):
		return cache[key]
	var image: Image = texture.get_data()
	if !image:
		return {"error": "image data not readable"}
	var k = size / units
	if rotated:
		image = _turned_to_landscape(image)
		k = image.get_size() / LANDSCAPE_UNITS
	image.lock()
	var result = {}
	#no title in the template: the name is never covered (identities)
	var title_spec = template.get("title", {})
	if title_spec and has_subname:
		#the name is printed higher; the subname under it stays in English
		if !template.has("title_with_subname"):
			title_spec = {}
			result["title"] = {"error": "subname: no title_with_subname in the template"}
		else:
			title_spec = template["title_with_subname"]
	if title_spec:
		if title_spec.get("orientation", "") == "vertical":
			result["title"] = _analyze_vertical_band(image, k, title_spec)
		else:
			result["title"] = _analyze_band(image, k, title_spec)
	#vertical tags (attachments: printed reading upwards, like upgrade names)
	if template["type_tag"].get("orientation", "") == "vertical":
		result["type_tag"] = _analyze_vertical_band(image, k, template["type_tag"])
	else:
		result["type_tag"] = _analyze_band(image, k, template["type_tag"])
	#traits on their own band (identities), else part of the text box
	if template.has("traits"):
		result["traits"] = _analyze_band(image, k, template["traits"])
	result["text_box"] = _analyze_text_box(image, k, template["text_box"])
	image.unlock()
	cache[key] = result
	return result

#UI 4-3-5d (R2): the main schemes of later waves print their text wider and
#lower than the frame MAIN_SCHEME_TEMPLATE was measured on (core, The
#Break-In!): the last letters of long lines and the bold "If this stage is
#completed..." line under the region stayed in English (56064b, 02004a,
#60161b). panel_probe: the card's own panel is measured (its paper: light,
#little colour) - its right edge on the region's rows, its bottom left of the
#threat box, and the threat box's corner (the lower rows whose paper ends
#further left). The template is only changed when English text ink lies
#outside its text area (right of ink_columns or under the region, inside the
#panel): frames it fits (core) are drawn exactly as before. Then the region,
#ink_columns and text styles reach the panel's edge, and the threat box is
#kept out (never text, never covered, the Korean lines end before it).
#Cached per card, image size and template
const PANEL_PAPER_V := 0.66
const PANEL_PAPER_S := 0.32
const PANEL_EDGE_RUN := 6
const PANEL_MIN_INK := 25
static func adapt_template(card_id: String, texture: Texture, template: Dictionary) -> Dictionary:
	var probe = template.get("panel_probe", {})
	if !probe or !texture or !template.get("rotated", false):
		return template
	var size = texture.get_size()
	if abs(size.x / size.y - CARD_UNITS.x / CARD_UNITS.y) > MAX_ASPECT_DIFFERENCE:
		return template
	if !Engine.has_meta("korean_card_panel_cache"):
		Engine.set_meta("korean_card_panel_cache", {})
	var cache: Dictionary = Engine.get_meta("korean_card_panel_cache")
	var key = card_id + "_" + str(size) + "_" + str(template.hash())
	if cache.has(key):
		return cache[key]
	var result = template
	var data: Image = texture.get_data()
	if data:
		var image = _turned_to_landscape(data)
		var k = image.get_size() / LANDSCAPE_UNITS
		image.lock()
		var found = _probe_panel(image, k, template["text_box"], probe)
		image.unlock()
		if found:
			result = template.duplicate(true)
			var spec = result["text_box"]
			var region: Rect2 = spec["region"]
			var right = found["right"]
			spec["region"] = Rect2(region.position, Vector2(max(region.size.x, right - 2 - region.position.x), max(region.size.y, found["bottom"] - 2 - region.position.y)))
			spec["ink_columns"] = Vector2(spec["ink_columns"].x, max(spec["ink_columns"].y, right - 4))
			if found.has("threat"):
				spec["keep_out"] = spec.get("keep_out", []) + [found["threat"]]
			for style in ["ability_style", "flavor_style"]:
				result[style]["right"] = max(result[style]["right"], right - 7)
			result["panel_adapted"] = found
	cache[key] = result
	return result

#{right, bottom, threat: Rect2 (if any)} when English text lies outside the
#template's text area, else {}. Only text LINES count (a grey picture or the
#frame next to the panel is not text): rows whose line runs across the right
#edge of ink_columns (ink on both sides of it, then letters with word gaps
#up to PANEL_WORD_GAP), and lines under the region that start at the
#text's left margin, on the panel's paper
const PANEL_WORD_GAP := 7
const PANEL_LINE_ROWS := 4
static func _probe_panel(image: Image, k: Vector2, spec: Dictionary, probe: Dictionary) -> Dictionary:
	var region: Rect2 = spec["region"]
	var cols: Vector2 = spec["ink_columns"]
	var max_right = int(probe.get("max_right", region.end.x + 40))
	var max_bottom = int(probe.get("max_bottom", region.end.y + 50))
	var edge = int(cols.y)
	#lines across the right edge
	var crossing = []
	for v in range(int(region.position.y), int(region.end.y)):
		var inside = false
		for u in range(edge - 6, edge + 1):
			if _is_ink(image, k, u, v, "dark"):
				inside = true
				break
		var end_u = -1
		if inside:
			var gap = 0
			for u in range(edge + 1, max_right):
				if _is_ink(image, k, u, v, "dark"):
					end_u = u
					gap = 0
				else:
					gap += 1
					if gap > PANEL_WORD_GAP:
						break
		crossing.append(end_u)
	var right = edge
	var run = 0
	for i in crossing.size():
		if crossing[i] > edge:
			run += 1
			if run >= PANEL_LINE_ROWS:
				for j in range(i - run + 1, i + 1):
					right = max(right, crossing[j] + 3)
		else:
			run = 0
	#lines under the region: rows on paper whose first ink is near the left
	#margin, in groups of PANEL_LINE_ROWS+ rows, each group at most
	#2 * PANEL_LINE_ROWS + 4 rows under the last text
	var probe_w = int(probe.get("bottom_probe_width", 120))
	var bottom = int(region.end.y)
	var last_text = int(region.end.y) - 1
	var group = 0
	for v in range(int(region.end.y) - 2, max_bottom):
		if v - last_text > 2 * PANEL_LINE_ROWS + 6 and group == 0:
			break
		var paper = 0
		var first_ink = -1
		for u in range(int(cols.x), int(cols.x) + probe_w):
			if _is_panel_paper(image, k, u, v):
				paper += 1
			elif first_ink < 0 and _is_ink(image, k, u, v, "dark"):
				first_ink = u
		var text_row = paper > probe_w * 0.5 and first_ink >= 0 and first_ink <= int(cols.x) + 12
		if text_row:
			group += 1
			if group >= PANEL_LINE_ROWS and v >= int(region.end.y):
				last_text = v
		else:
			if group >= PANEL_LINE_ROWS:
				last_text = v - 1
			group = 0
	if last_text >= int(region.end.y):
		bottom = last_text + 4
	if right <= edge and bottom <= int(region.end.y):
		return {}
	var result = {"right": max(right, int(region.end.x) + 2), "bottom": max(bottom, int(region.end.y) + 2)}
	#the threat box (B sides): left of it on the lower rows the paper ends
	#further left than the text's right edge: kept out
	if bottom > int(region.end.y):
		var threat_top = -1
		var threat_left = result["right"]
		for v in range(int(region.end.y) - 30, bottom):
			var e = _solid_edge(image, k, v, int(cols.x) + 60, result["right"])
			if e < result["right"] - 3:
				if threat_top < 0:
					threat_top = v
				threat_left = min(threat_left, e)
		if threat_top >= 0:
			result["threat"] = Rect2(threat_left - 1, threat_top - 1, LANDSCAPE_UNITS.x - threat_left + 1, LANDSCAPE_UNITS.y - threat_top + 1)
	return result

static func _is_panel_paper(image: Image, k: Vector2, u: float, v: float) -> bool:
	var c = image.get_pixel(int(u * k.x), int(v * k.y))
	return c.v > PANEL_PAPER_V and c.s < PANEL_PAPER_S

#the leftmost column from which the row is mostly not paper up to max_u
#(the threat box: dark, its white digits under 40%); max_u when none. Text
#is never that: paper between its letters and after its last word
static func _solid_edge(image: Image, k: Vector2, v: int, from_u: int, max_u: int) -> int:
	var paper = 0
	var best = max_u
	for u in range(max_u, from_u - 1, -1):
		if _is_panel_paper(image, k, u, v):
			paper += 1
		var width = max_u - u + 1
		if width >= 8 and paper <= width * 0.4:
			best = u
	return best

static func _paper_edge(image: Image, k: Vector2, v: int, from_u: int, max_u: int) -> int:
	var run = 0
	for u in range(from_u, max_u + 1):
		if _is_panel_paper(image, k, u, v):
			run = 0
		else:
			run += 1
			if run >= PANEL_EDGE_RUN:
				return u - PANEL_EDGE_RUN + 1
	return max_u

#the image of a horizontal card as it is read: the portrait image turned a
#quarter turn clockwise (landscape (u, v) = portrait (v, height - 1 - u))
static func _turned_to_landscape(image: Image) -> Image:
	var w = image.get_width()
	var h = image.get_height()
	var result = Image.new()
	result.create(h, w, false, Image.FORMAT_RGBA8)
	image.lock()
	result.lock()
	for u in h:
		for v in w:
			result.set_pixel(u, v, image.get_pixel(v, h - 1 - u))
	result.unlock()
	image.unlock()
	return result

#true when an analyzed part can be used
static func part_ok(part) -> bool:
	return typeof(part) == TYPE_DICTIONARY and !part.empty() and !part.has("error")

static func _is_ink(image: Image, k: Vector2, x: float, y: float, ink: String, keep_out := []) -> bool:
	for r in keep_out:
		if r.has_point(Vector2(x, y)):
			return false
	var c = image.get_pixel(int(x * k.x), int(y * k.y))
	var lum = (c.r + c.g + c.b) / 3.0
	if ink == "light":
		return lum > 0.72
	return lum < 0.45

#runs of consecutive true / false values: [[start, end, value], ...]
static func _runs(flags: Array) -> Array:
	var result = []
	var start = 0
	for i in range(1, flags.size() + 1):
		if i == flags.size() or flags[i] != flags[start]:
			result.append([start, i - 1, flags[start]])
			start = i
	return result

#widest text-free run (at least 3 long), with one unit margin on each side
#(anti-aliasing). Returns [start, length] or [] if none
static func _widest_clean_run(ink_flags: Array) -> Array:
	var best = []
	for r in _runs(ink_flags):
		if !r[2] and r[1] - r[0] + 1 >= 3:
			if !best or r[1] - r[0] > best[1] - best[0]:
				best = r
	if !best:
		return []
	return [best[0] + 1, max(1, best[1] - best[0] - 1)]

#a horizontal band (title, tag): text extent, and the widest text-free
#column range (stretched over the text to hide it).
#With unique_marker, a narrow first ink group followed by a wider gap than
#between letters (the printed unique star) is also returned as "marker"
static func _analyze_band(image: Image, k: Vector2, spec: Dictionary) -> Dictionary:
	var result = _analyze_band_once(image, k, spec)
	#UI 4-3-5d (R1): dark_band "adaptive_rows": on many later side schemes
	#the band is 3-5 rows higher or lower than on the core set (04028,
	#21028: band v 48-67; 02010: v 54-72; 56056: v 45-70), so the fixed
	#margin rows fall on paper or on the letters. Only when the fixed rows
	#fail: the band's rows are measured at its right end, the text rows
	#inside it (cards that pass with the fixed rows are unchanged)
	if result.has("error") and spec.get("dark_band", {}).get("adaptive_rows", false):
		var adapted = _adapt_dark_band_rows(image, k, spec)
		if adapted:
			var second = _analyze_band_once(image, k, adapted)
			#the measured text must be the whole printed tag (a glint over its
			#first letters makes them look like band: 21028)
			var expect = spec["dark_band"].get("expect_text", Vector2())
			if !second.has("error") and expect and (second["text"].position.x > expect.x or second["text"].end.x < expect.y):
				return _restored_band_or(result, image, k, spec)
			if !second.has("error"):
				second["adapted_rows"] = [adapted["region"].position.y, adapted["region"].end.y - 1]
				return second
	#UI 4-3-5d (R6): adaptive_tag (main scheme tags): the band is 6 rows
	#higher or lower from card to card (27087b text v 52-60, 01097b v 58-66)
	#and its bottom edge slants up to the right: with the fixed rows, the
	#paper under it looked like text running out of the region (63 faces).
	#Only when the fixed rows fail: the text rows and the band's extent are
	#measured (see _adapt_tag_rows)
	if result.has("error") and spec.get("adaptive_tag", false):
		var tag = _adapt_tag_rows(image, k, spec)
		if tag:
			var third = _analyze_band_once(image, k, tag)
			if !third.has("error"):
				third["adapted_rows"] = [tag["ink_rows"].x, tag["ink_rows"].y]
				return third
	#UI 4-3-5d: titles printed a little higher or lower than the region
	#(15013, 18012, 27031: their letters' lower edge stayed under the Korean
	#name): the region and its ink rows grown 1-3 rows each side (the name
	#stays centered), when the text is then wholly inside
	if result.has("error") and "outside the region's rows" in result["error"]:
		for g in [1, 2, 3]:
			var grown = spec.duplicate()
			var r: Rect2 = spec["region"]
			grown["region"] = Rect2(r.position.x, r.position.y - g, r.size.x, r.size.y + 2 * g)
			if spec.has("ink_rows"):
				grown["ink_rows"] = Vector2(spec["ink_rows"].x - g, spec["ink_rows"].y + g)
			var fourth = _analyze_band_once(image, k, grown)
			if !fourth.has("error"):
				fourth["adapted_rows"] = [grown["region"].position.y, grown["region"].end.y - 1]
				return fourth
	#UI 4-3-5d: or moved 1-3 rows, same height (growing reaches the band's
	#border or the art: 20002 printed 1 row higher, 17028 2 rows lower).
	#Also for a tag whose rows reach a light border line (newer resources,
	#21018: text v 277-284, the box's top border at v 288 is light on every
	#column: "text reaches the region border")
	if result.has("error") and ("outside the region's rows" in result["error"] or ("reaches the region border" in result["error"] and !spec.get("dark_band", {}) and spec.get("orientation", "") != "vertical" and !spec.get("vertical", false))):
		for d in [1, -1, 2, -2, 3, -3]:
			var moved = spec.duplicate()
			var r: Rect2 = spec["region"]
			moved["region"] = Rect2(r.position.x, r.position.y + d, r.size.x, r.size.y)
			if spec.has("ink_rows"):
				moved["ink_rows"] = Vector2(spec["ink_rows"].x + d, spec["ink_rows"].y + d)
			var fifth = _analyze_band_once(image, k, moved)
			if !fifth.has("error"):
				fifth["adapted_rows"] = [moved["region"].position.y, moved["region"].end.y - 1]
				return fifth
	return _restored_band_or(result, image, k, spec)

#P11 (inpaint_fallback, set by the overlay when the card can't be done
#otherwise): the band and its letters measured on the card, the letters
#taken out pixel by pixel (KoreanCardOverlay._draw_restored); else result
static func _restored_band_or(result: Dictionary, image: Image, k: Vector2, spec: Dictionary) -> Dictionary:
	if result.has("error") and spec.get("inpaint_fallback", false):
		var restored = _restorable_band(image, k, spec)
		if !restored.has("error"):
			restored["fixed_error"] = result["error"]
			return restored
		result["restore_error"] = restored["error"]
	return result

#P11: a band whose text the measures above can't hide (its rows moved, a
#watermark stripe or a glint across it, letters lighter than the "light"
#ink test: 15011's grey ALLY, the side schemes' SIDE SCHEME across the
#watermark's stripe). Searched RESTORE_BAND_WINDOW rows around the region:
#- the band's rows: the run of rows (8+) where most of the region's columns
#  are the band's colour (dark under light text, light under dark text),
#  the one overlapping the region most
#- its letters: shapes (8-connected) of pixels unlike the band by
#  RESTORE_BAND_CONTRAST (from its median), inside the band's rows (never on
#  its first or last row: a border line, the slanted ends' white edge or the
#  art go on past them), at least 4 rows high
#- the text: those shapes; it must not reach the region's ends (cut)
#{"text", "cover", "inpaint", "dark_text"} or {"error"}
const RESTORE_BAND_WINDOW := Vector2(8, 8)
const RESTORE_BAND_CONTRAST := 0.25
const RESTORE_BAND_CORE := 0.4
const RESTORE_BAND_AROUND := 0.7
const RESTORE_BAND_GAP := 12
#(a letter's distance to the next: 1-3 units)
const RESTORE_BAND_JOIN := 3
const RESTORE_BAND_CHECK := 4
static func _restorable_band(image: Image, k: Vector2, spec: Dictionary) -> Dictionary:
	#(vertical bands, read upwards: measured transposed, x along the band
	#and y across it; the rects returned are turned back)
	var vertical = spec.get("orientation", "") == "vertical" or spec.get("vertical", false)
	var region: Rect2 = spec["region"]
	if vertical:
		region = Rect2(region.position.y, region.position.x, region.size.y, region.size.x)
	var light_text = spec["ink"] == "light"
	var x0 = int(region.position.x)
	var x1 = int(region.end.x) - 1
	var across_max = (image.get_width() / k.x if vertical else image.get_height() / k.y) - 1
	var y_top = int(max(0, region.position.y - RESTORE_BAND_WINDOW.x))
	var y_bot = int(min(across_max, region.end.y - 1 + RESTORE_BAND_WINDOW.y))
	var band_rows = []
	for y in range(y_top, y_bot + 1):
		var n = 0
		for x in range(x0, x1 + 1):
			var lum = _band_lum(image, k, x, y, vertical)
			if (light_text and lum < 0.45) or (!light_text and lum > 0.72):
				n += 1
		band_rows.append(n >= (x1 - x0 + 1) * 0.45)
	var best = []
	var best_overlap = 0
	for r in _runs(band_rows):
		if !r[2] or r[1] - r[0] + 1 < 8:
			continue
		var overlap = min(y_top + r[1], region.end.y - 1) - max(y_top + r[0], region.position.y) + 1
		if overlap > best_overlap:
			best = r
			best_overlap = overlap
	if !best:
		return {"error": "restoration: no band found"}
	var bt = y_top + best[0]
	var bb = y_top + best[1]
	var w = x1 - x0 + 1
	var h = bb - bt + 1
	var lums = []
	var values = []
	for y in range(bt, bb + 1):
		for x in range(x0, x1 + 1):
			var lum = _band_lum(image, k, x, y, vertical)
			lums.append(lum)
			values.append(lum)
	values.sort()
	var level = values[values.size() / 2]
	var mask = PoolByteArray()
	mask.resize(w * h)
	for i in w * h:
		var lum = lums[i]
		#(the letters' cores: a watermark's stripe across the band is lighter
		#than it too, joined to the letters it crosses at RESTORE_BAND_CONTRAST
		#(21110's SIDE was left out with it, in English))
		mask[i] = 1 if (light_text and lum > level + RESTORE_BAND_CORE) or (!light_text and lum < level - RESTORE_BAND_CORE) else 0
	#shapes inside the band's rows, 4+ rows high
	var seen = PoolByteArray()
	seen.resize(w * h)
	for i in w * h:
		seen[i] = 0
	var found = []
	var left_out = []
	for start in w * h:
		if !mask[start] or seen[start]:
			continue
		var shape = [start]
		seen[start] = 1
		var n = 0
		var sx0 = 9999
		var sx1 = -1
		var sy0 = 9999
		var sy1 = -1
		while n < shape.size():
			var i = shape[n]
			n += 1
			var x = i % w
			var y = i / w
			sx0 = min(sx0, x)
			sx1 = max(sx1, x)
			sy0 = min(sy0, y)
			sy1 = max(sy1, y)
			for dy in [-1, 0, 1]:
				for dx in [-1, 0, 1]:
					var nx = x + dx
					var ny = y + dy
					if nx >= 0 and ny >= 0 and nx < w and ny < h and mask[ny * w + nx] and !seen[ny * w + nx]:
						seen[ny * w + nx] = 1
						shape.append(ny * w + nx)
		if sy1 - sy0 + 1 < 4:
			continue
		#(on the band's edge rows: a border line, the slanted ends' white
		#edge, the art; or a letter joined to them, see below)
		if sy0 == 0 or sy1 == h - 1:
			left_out.append([sx0, sx1, sy0, sy1])
			continue
		#a letter is printed on the band: around it (2 units), the pixels
		#not unlike the band are the band's colour (art beside the band,
		#its frame bar are not: 40093, 40117's SIDE SCHEME next to the art)
		var band_px = 0
		var other_px = 0
		for y in range(max(0, sy0 - 2), min(h, sy1 + 3)):
			for x in range(max(0, sx0 - 2), min(w, sx1 + 3)):
				var i = y * w + x
				if mask[i]:
					continue
				if (light_text and lums[i] < 0.45) or (!light_text and lums[i] > 0.72):
					band_px += 1
				else:
					other_px += 1
		if band_px < (band_px + other_px) * RESTORE_BAND_AROUND:
			left_out.append([sx0, sx1, sy0, sy1])
			continue
		found.append([sx0, sx1, sy0, sy1])
	#letters are about as high: up to 1.6 times the median height (small
	#capitals are higher than the others; art next to the band is higher)
	var heights = []
	for s in found:
		heights.append(s[3] - s[2] + 1)
	heights.sort()
	if heights:
		var median = heights[heights.size() / 2]
		var kept = []
		for s in found:
			if s[3] - s[2] + 1 <= median * 1.6:
				kept.append(s)
			else:
				left_out.append(s)
		found = kept
	#the text: the widest chain of letters, RESTORE_BAND_GAP units apart at
	#most (a word's letters and the space between words)
	#(by their left column; static: no sort_custom object)
	for i in range(1, found.size()):
		var j = i
		while j > 0 and found[j - 1][0] > found[j][0]:
			var t = found[j - 1]
			found[j - 1] = found[j]
			found[j] = t
			j -= 1
	var chains = []
	for s in found:
		if chains and s[0] - chains[-1][1] <= RESTORE_BAND_GAP:
			var c = chains[-1]
			chains[-1] = [c[0], max(c[1], s[1]), min(c[2], s[2]), max(c[3], s[3]), c[4] + 1]
		else:
			chains.append([s[0], s[1], s[2], s[3], 1])
	var chain = []
	for c in chains:
		if !chain or c[1] - c[0] > chain[1] - chain[0]:
			chain = c
	if !chain or chain[4] < 2:
		return {"error": "restoration: no letters found in the band (v %d-%d)" % [bt, bb]}
	#every letter of the band is in the text: a letter-like shape on its
	#rows (half of them at least, 0.6 of the median height or more) apart
	#from it is a word left out (too far from the others), it would stay
	#in English
	var letter_rows = chain[3] - chain[2] + 1
	var apart = 0
	for s in found:
		if s[1] < chain[0] or s[0] > chain[1]:
			var on_rows = min(s[3], chain[3]) - max(s[2], chain[2]) + 1
			if on_rows >= letter_rows / 2 and s[3] - s[2] + 1 >= heights[heights.size() / 2] * 0.6:
				apart += 1
	if apart:
		return {"error": "restoration: %d letter shapes of the band apart from the measured text" % apart}
	#the text must not reach the region's ends (a longer name goes on past
	#them: 21006's ENERGY): no letter, nor a letter-sized shape on its rows,
	#at the region's first or last 2 columns
	for s in found + left_out:
		var at_end = s[0] <= 1 or s[1] >= w - 2
		var on_rows = min(s[3], chain[3]) - max(s[2], chain[2]) + 1
		var letter_sized = s[1] - s[0] + 1 <= letter_rows * 1.5 and s[3] - s[2] + 1 <= letter_rows + 3
		if at_end and on_rows >= letter_rows / 2 and letter_sized:
			return {"error": "restoration: a letter at the region's end (u %d-%d): the text may go on past it" % [x0 + s[0], x0 + s[1]]}
	var tx0 = chain[0]
	var tx1 = chain[1]
	var ty0 = chain[2]
	var ty1 = chain[3]
	#a shape left out next to the text, on its rows: maybe its first or last
	#letter (joined to the band's edge: 27008's U), never left as it is
	var letter_h = ty1 - ty0 + 1
	for s in left_out:
		var rows = min(s[3], ty1) - max(s[2], ty0) + 1
		#(letter-sized: the slanted ends' white edge, a border, the art are
		#wider or higher)
		if s[1] - s[0] + 1 > letter_h * 1.5 or s[3] - s[2] + 1 > letter_h + 3:
			continue
		#(a word's distance: a letter left out on the watermark's stripe,
		#21110's SIDE, is no farther than that)
		if s[1] >= tx0 - RESTORE_BAND_GAP and s[0] <= tx1 + RESTORE_BAND_GAP and rows >= (ty1 - ty0 + 1) / 2:
			return {"error": "restoration: a shape joined to the band's edge or the art next to the text (u %d-%d): maybe a letter" % [x0 + s[0], x0 + s[1]]}
	if tx0 <= 0 or tx1 >= w - 1:
		return {"error": "restoration: the text reaches the region's end (cut?)"}
	var text = Rect2(x0 + tx0, bt + ty0, tx1 - tx0 + 1, ty1 - ty0 + 1)
	#the printed tag's known width (dark_band expect_text: SIDE SCHEME, at
	#least that wide wherever it is printed): a narrower text is a part of it
	var expect = spec.get("dark_band", {}).get("expect_text", Vector2())
	if expect and text.size.x < expect.y - expect.x:
		return {"error": "restoration: text %d wide, the printed tag is %d at least: letters missed" % [text.size.x, expect.y - expect.x]}
	#(the cover: 2 columns more each side, the band's inner rows; only the
	#letter pixels change in it)
	#(P11: the letters' rows and 1 more each side only: a decoration over
	#the band's other rows, 27004's dots and red line, stays)
	var cover = Rect2(text.position.x - 2, text.position.y - 1, text.size.x + 4, text.size.y + 2).clip(Rect2(x0, bt + 1, w, h - 2))
	#(the band's first and last rows and past them: never colours for the
	#letters, a border's colour there makes stripes down the band)
	var holes = [Rect2(cover.position.x - 8, bt - 8, cover.size.x + 16, 9), Rect2(cover.position.x - 8, bb, cover.size.x + 16, 9)]
	#the residue check's area (KoreanCardOverlay._band_letters_left): the
	#text's rows (1 more each side, inside the band), RESTORE_BAND_CHECK
	#units past its ends (a first or last letter left beside it: 27008's U)
	var check_top = max(text.position.y - 1, bt + 1)
	var check = Rect2(text.position.x - RESTORE_BAND_CHECK, check_top, text.size.x + 2 * RESTORE_BAND_CHECK, min(text.end.y + 1, bb) - check_top)
	var result = {"text": text, "cover": cover, "inpaint": true, "dark_text": !light_text, "band_rows": [bt, bb], "holes": holes, "check": check}
	if vertical:
		for key in ["text", "cover", "check"]:
			result[key] = _transposed(result[key])
		result["holes"] = [_transposed(holes[0]), _transposed(holes[1])]
		result["vertical"] = true
	return result

static func _transposed(r: Rect2) -> Rect2:
	return Rect2(r.position.y, r.position.x, r.size.y, r.size.x)

#luminance at (along, across) of a band: (x, y), or (y, x) for vertical bands
static func _band_lum(image: Image, k: Vector2, along: int, across: int, vertical: bool) -> float:
	var c = image.get_pixel(int((across if vertical else along) * k.x), int((along if vertical else across) * k.y))
	return (c.r + c.g + c.b) / 3.0

#the text rows of a tag on a dark band (rows where 4%-60% of the band's
#first 50 columns are light: letters, not paper or band), and the band's
#columns (see below). The spec with those rows (the cover: 1 row more each
#side) and columns. {} if unclear
static func _adapt_tag_rows(image: Image, k: Vector2, spec: Dictionary) -> Dictionary:
	var region: Rect2 = spec["region"]
	#adaptive_window: rows searched above and under the region (player
	#cards: the band is up to 8 rows off, 16016)
	var window: Vector2 = spec.get("adaptive_window", Vector2(6, 4))
	#(from the 4th column: the card's light border at the region's left end)
	var x0 = int(region.position.x) + 3
	var x1 = int(min(region.end.x, region.position.x + 50))
	var text_rows = []
	var top = int(region.position.y) - int(window.x)
	for y in range(top, int(region.end.y) + int(window.y) + 1):
		var light = 0
		for x in range(x0, x1):
			if _is_ink(image, k, x, y, spec["ink"]):
				light += 1
		var f = float(light) / (x1 - x0)
		text_rows.append(f >= 0.04 and f <= 0.6)
	#the longest run (1 row gaps bridged)
	for i in range(1, text_rows.size() - 1):
		if !text_rows[i] and text_rows[i - 1] and text_rows[i + 1]:
			text_rows[i] = true
	#light fraction of each row (the band's rows around the text: under 4%)
	var fractions = []
	for y in range(top, int(region.end.y) + int(window.y) + 3):
		var light = 0
		for x in range(x0, x1):
			if _is_ink(image, k, x, y, spec["ink"]):
				light += 1
		fractions.append(float(light) / (x1 - x0))
	#the longest run with dark band rows above and under it (2 rows away:
	#16016's white vertical title band under the tag was taken for text)
	var best = []
	for r in _runs(text_rows):
		if !r[2] or r[0] < 2 or r[1] + 2 >= fractions.size():
			continue
		if fractions[r[0] - 2] >= 0.04 or fractions[r[1] + 2] >= 0.04:
			continue
		if !best or r[1] - r[0] > best[1] - best[0]:
			best = r
	if !best or best[1] - best[0] + 1 < 6 or best[1] - best[0] + 1 > 14:
		return {}
	var t0 = top + best[0]
	var t1 = top + best[1]
	#the band's columns: not paper (light on all the text rows but one).
	#A letter's stem is light on all its rows too, but at most 2 columns
	#wide: paper runs of up to 2 columns are bridged
	var band = []
	for x in range(int(region.position.x), int(region.end.x)):
		var light = 0
		for y in range(t0, t1 + 1):
			if _is_ink(image, k, x, y, spec["ink"]):
				light += 1
		band.append(light < t1 - t0)
	for r in _runs(band):
		if !r[2] and r[1] - r[0] < 2 and r[0] > 0 and r[1] < band.size() - 1:
			for i in range(r[0], r[1] + 1):
				band[i] = true
	var longest = []
	for r in _runs(band):
		if r[2] and (!longest or r[1] - r[0] > longest[1] - longest[0]):
			longest = r
	if !longest or longest[1] - longest[0] < 30:
		return {}
	var adapted = spec.duplicate(true)
	adapted["region"] = Rect2(region.position.x + longest[0], t0 - 1, longest[1] - longest[0] + 1, t1 - t0 + 3)
	adapted["ink_rows"] = Vector2(t0, t1)
	return adapted

#the rows of a dark_band spec measured on the card: the band's rows where
#its right end (10 columns) is dark, the text rows (light ink from u 200
#on: art left of the band is not text) inside it with 2+ dark rows above
#and under them. {} when not found
static func _adapt_dark_band_rows(image: Image, k: Vector2, spec: Dictionary) -> Dictionary:
	var region: Rect2 = spec["region"]
	var right = int(region.end.x) - 1
	var top = int(region.position.y) - 12
	var bottom = int(region.end.y) + 8
	var dark_rows = []
	for y in range(top, bottom + 1):
		var dark = true
		for x in range(right - 9, right + 1):
			if !_is_ink(image, k, x, y, "dark"):
				dark = false
				break
		dark_rows.append(dark)
	var best = []
	for r in _runs(dark_rows):
		if r[2] and (!best or r[1] - r[0] > best[1] - best[0]):
			best = r
	if !best or best[1] - best[0] + 1 < 12:
		return {}
	var band_top = top + best[0]
	var band_bottom = top + best[1]
	var text_top = -1
	var text_bottom = -1
	for y in range(band_top + 1, band_bottom):
		var light = 0
		for x in range(max(200, int(region.position.x)), right - 9):
			if _is_ink(image, k, x, y, "light"):
				light += 1
		if light >= 2:
			if text_top < 0:
				text_top = y
			text_bottom = y
	if text_top < 0 or text_top - band_top < 2 or band_bottom - text_bottom < 2:
		return {}
	var adapted = spec.duplicate(true)
	adapted["region"] = Rect2(region.position.x, band_top + 1, region.size.x, band_bottom - band_top - 1)
	adapted["ink_rows"] = Vector2(text_top - 1, text_bottom + 1)
	#margin rows next to the text, like the fixed ones (the band's top and
	#bottom edges are uneven at its left end: 02010)
	#and one row away from it (anti-aliased letter tops: 02010), when the
	#band leaves room
	var above = Vector2(max(band_top + 1, text_top - 5), text_top - 2) if text_top - 2 >= band_top + 1 else Vector2(text_top - 1, text_top - 1)
	var under = Vector2(text_bottom + 2, min(band_bottom - 1, text_bottom + 3)) if text_bottom + 2 <= band_bottom - 1 else Vector2(text_bottom + 1, text_bottom + 1)
	adapted["dark_band"]["margin_rows"] = [above, under]
	return adapted

static func _analyze_band_once(image: Image, k: Vector2, spec: Dictionary) -> Dictionary:
	var region: Rect2 = spec["region"]
	var rows = spec.get("ink_rows", Vector2(region.position.y, region.end.y - 1))
	#dark_band: the text is printed on a dark band whose left end changes
	#from card to card (art, frame): region is only the search area, the
	#band is found in it and the text is measured inside the band only
	var dark_band = spec.get("dark_band", {})
	if dark_band:
		var band = _find_dark_band(image, k, region, dark_band["margin_rows"], dark_band.get("right_slack", 0))
		if !band:
			return {"error": "no dark band at the right end of the region"}
		region = Rect2(band[0], region.position.y, band[1] - band[0] + 1, region.size.y)
	var ink_columns = []
	for x in range(int(region.position.x), int(region.end.x)):
		var has_ink = false
		for y in range(int(rows.x), int(rows.y) + 1):
			if _is_ink(image, k, x, y, spec["ink"]):
				has_ink = true
				break
		ink_columns.append(has_ink)
	#edge_frame_trim (UI 4-3-5d, main scheme tags): a sliver of light frame
	#at the region's end (at most 3 columns, then at least 4 columns without
	#ink: 16073a's frame at u 10-11) is no text: left out (never covered)
	if spec.get("edge_frame_trim", false):
		ink_columns = _trim_edge_frame(ink_columns)
	var first = ink_columns.find(true)
	var last = ink_columns.find_last(true)
	if first < 0:
		return {"error": "no text found"}
	#UI 4-3-5d: dark text (titles) going on above or under the region's rows
	#(newer frames print the title lower: 27031, its letters' lower half
	#stayed under the Korean name). A row just outside with 5%-70% of the
	#text's columns inked is letters, not the band's border (0% or ~100%)
	if spec["ink"] == "dark" and !dark_band and !spec.get("vertical", false):
		for y in [int(region.position.y) - 1, int(region.end.y), int(region.end.y) + 1]:
			var inked = 0
			for x in range(int(region.position.x) + first, int(region.position.x) + last + 1):
				if _is_ink(image, k, x, y, "dark"):
					inked += 1
			var f = float(inked) / max(1, last - first + 1)
			if f > 0.05 and f < 0.7:
				return {"error": "text goes on outside the region's rows (v %d): it would be partly hidden" % y}
	#text_inside: the whole text must be in the region (else it may go on
	#outside it, and would only be partly hidden)
	if spec.get("text_inside", false) and (first == 0 or last == ink_columns.size() - 1):
		if dark_band:
			return {"error": "text reaches the end of the dark band (u %d-%d: cut, or art next to it?)" % [region.position.x, region.end.x - 1]}
		return {"error": "text reaches the region border (cut?)"}
	var source_flags = ink_columns
	if dark_band:
		#only columns dark over the whole cover height can be stretched over
		#the text (not the band's end, a frame line or a glint)
		source_flags = []
		for i in ink_columns.size():
			source_flags.append(ink_columns[i] or !_is_dark_column(image, k, region.position.x + i, Vector2(region.position.y, region.end.y - 1)))
	elif spec.get("source_uniform", false):
		#bands with a horizontal gradient at their ends: only the columns as
		#bright as the band's background can be stretched over the text
		source_flags = _non_background_columns(image, k, region, rows, ink_columns)
		#only when no background is found so (cards passing are unchanged)
		if !_widest_clean_run(source_flags) and spec.get("background_from_runs", true):
			source_flags = _non_background_columns(image, k, region, rows, ink_columns, true)
	var clean = _widest_clean_run(source_flags)
	if !clean:
		return {"error": "no text-free background to hide the text with"}
	var x0 = region.position.x
	var cover_start = max(region.position.x, x0 + first - 2)
	var result = {
		"text": Rect2(x0 + first, region.position.y, last - first + 1, region.size.y),
		"cover": Rect2(cover_start, region.position.y, min(region.end.x, x0 + last + 3) - cover_start, region.size.y),
		"source": Rect2(x0 + clean[0], region.position.y, clean[1], region.size.y),
	}
	if spec.get("unique_marker", false):
		var runs = _runs(ink_columns)
		#runs: [clean..] first ink group, gap, next ink group...
		var ink_runs = []
		var gaps_after = []
		for i in runs.size():
			if runs[i][2]:
				ink_runs.append(runs[i])
				gaps_after.append(runs[i + 1][1] - runs[i + 1][0] + 1 if i + 1 < runs.size() else 0)
		if ink_runs.size() >= 2:
			var w = ink_runs[0][1] - ink_runs[0][0] + 1
			#star: 9-10 wide, 5-6 gap; letters are 2-3 apart (measured)
			#marker_min_gap: some frames print the star closer to the name
			#(supports: 2 on The Golden City, 5 on Stark Tower)
			if w <= 12 and gaps_after[0] >= spec.get("marker_min_gap", 4):
				result["marker"] = Rect2(x0 + ink_runs[0][0] - 1, region.position.y, w + 2, region.size.y)
				#marker_ink_rows (UI 4-3-4b): only the ink rows are copied (the
				#band's ends have their own borders above and under the star:
				#player side schemes)
				if spec.get("marker_ink_rows", false):
					result["marker"] = Rect2(x0 + ink_runs[0][0] - 1, rows.x, w + 2, rows.y - rows.x + 1)
				result["name_text"] = Rect2(x0 + ink_runs[1][0], region.position.y, last - ink_runs[1][0] + 1, region.size.y)
	return result

#the dark band of a dark_band spec: [first column, last column], found from
#the region's right end (always on the band) going left while the band's
#margin rows (above and under the text) are dark. Art, a frame line or a
#glint at the band's end are lighter there and stop it. [] if the region's
#right end is not on a dark band
static func _trim_edge_frame(flags: Array) -> Array:
	var result = flags.duplicate()
	for from_end in [false, true]:
		var n = result.size()
		var i = 0
		while i < n and result[n - 1 - i if from_end else i]:
			i += 1
		if i == 0 or i > 3:
			continue
		var gap = 0
		while i + gap < n and !result[n - 1 - (i + gap) if from_end else i + gap]:
			gap += 1
		if gap >= 4 and i + gap < n:
			for j in i:
				result[n - 1 - j if from_end else j] = false
	return result

static func _find_dark_band(image: Image, k: Vector2, region: Rect2, margin_rows: Array, right_slack := 0) -> Array:
	var last = int(region.end.x) - 1
	#UI 4-3-5d: right_slack: the band's very end lighter on its margin rows
	#(a watermark's stripe or a glint over the last columns: 21116, 21028,
	#u ~274-289): the band is looked for from the first dark column at most
	#right_slack columns further left. A band dark at the region's end (every
	#card that passed) is found as before
	for _i in right_slack:
		var dark_end = true
		for rows in margin_rows:
			if !_is_dark_column(image, k, last, rows):
				dark_end = false
				break
		if dark_end:
			break
		last -= 1
	var first = last + 1
	for x in range(last, int(region.position.x) - 1, -1):
		var dark = true
		for rows in margin_rows:
			if !_is_dark_column(image, k, x, rows):
				dark = false
				break
		if !dark:
			break
		first = x
	if first > last:
		return []
	return [first, last]

#true when the pixels of column x are dark (the "dark" ink test) on all
#rows from rows.x to rows.y
static func _is_dark_column(image: Image, k: Vector2, x: int, rows: Vector2) -> bool:
	for y in range(int(rows.x), int(rows.y) + 1):
		if !_is_ink(image, k, x, y, "dark"):
			return false
	return true

#true for the columns that can't be used to hide text: ink, or text-free
#but darker than the band's background (its brightest text-free columns)
#background_from_runs (UI 4-3-5d): the background's brightness is measured
#only on text-free runs of 3+ columns (the newer supports' names have a
#bright 1-2 column halo between letters, 0.92-0.94, over a 0.87-0.90 band:
#no column of the band was background, 34 names stayed in English)
static func _non_background_columns(image: Image, k: Vector2, region: Rect2, rows: Vector2, ink_columns: Array, from_runs := false) -> Array:
	var means = []
	var best = 0.0
	for i in ink_columns.size():
		var total = 0.0
		for y in range(int(rows.x), int(rows.y) + 1):
			var c = image.get_pixel(int((region.position.x + i) * k.x), int(y * k.y))
			total += (c.r + c.g + c.b) / 3.0
		var mean = total / (rows.y - rows.x + 1)
		means.append(mean)
		if !ink_columns[i]:
			best = max(best, mean)
	if from_runs:
		#the brightest run's median (a run may have a halo column too)
		var run_best = -1.0
		for r in _runs(ink_columns):
			if !r[2] and r[1] - r[0] + 1 >= 3:
				var values = means.slice(r[0], r[1])
				values.sort()
				run_best = max(run_best, values[values.size() / 2])
		if run_best >= 0:
			best = run_best
	var result = []
	for i in ink_columns.size():
		result.append(ink_columns[i] or means[i] < best - 0.03)
	return result

#a vertical band (upgrade names, printed reading upwards): same as
#_analyze_band along the y axis
static func _analyze_vertical_band(image: Image, k: Vector2, spec: Dictionary) -> Dictionary:
	return _restored_band_or(_analyze_vertical_band_once(image, k, spec), image, k, spec)

static func _analyze_vertical_band_once(image: Image, k: Vector2, spec: Dictionary) -> Dictionary:
	var region: Rect2 = spec["region"]
	var cols = spec.get("ink_columns", Vector2(region.position.x, region.end.x - 1))
	var ink_rows = []
	for y in range(int(region.position.y), int(region.end.y)):
		var has_ink = false
		for x in range(int(cols.x), int(cols.y) + 1):
			if _is_ink(image, k, x, y, spec["ink"]):
				has_ink = true
				break
		ink_rows.append(has_ink)
	var first = ink_rows.find(true)
	var last = ink_rows.find_last(true)
	if first < 0:
		return {"error": "no text found"}
	#text_inside: see _analyze_band
	if spec.get("text_inside", false) and (first == 0 or last == ink_rows.size() - 1):
		return {"error": "text reaches the region border (cut?)"}
	var clean = _widest_clean_run(ink_rows)
	if !clean:
		return {"error": "no text-free background to hide the text with"}
	var y0 = region.position.y
	var cover_start = max(region.position.y, y0 + first - 2)
	var result = {
		"text": Rect2(region.position.x, y0 + first, region.size.x, last - first + 1),
		"cover": Rect2(region.position.x, cover_start, region.size.x, min(region.end.y, y0 + last + 3) - cover_start),
		"source": Rect2(region.position.x, y0 + clean[0], region.size.x, clean[1]),
		"vertical": true,
	}
	#unique_marker: the printed star is the name's first ink group, at its
	#bottom (reading upwards): 9 rows, 4-5 rows apart from the letters
	#(letters: 1-3 apart; measured). Same rule as _analyze_band. The text
	#and cover without it are returned as well: KoreanCardOverlay uses them
	#for cards that are unique in their data only (the star stays printed)
	if spec.get("unique_marker", false):
		var ink_runs = []
		for r in _runs(ink_rows):
			if r[2]:
				ink_runs.append(r)
		if ink_runs.size() >= 2:
			var star = ink_runs[-1]
			var before = ink_runs[-2]
			var h = star[1] - star[0] + 1
			if h <= 12 and star[0] - before[1] - 1 >= 4:
				result["marker"] = Rect2(region.position.x, y0 + star[0] - 1, region.size.x, h + 2)
				result["text_without_marker"] = Rect2(region.position.x, y0 + first, region.size.x, before[1] - first + 1)
				result["cover_without_marker"] = Rect2(region.position.x, cover_start, region.size.x, y0 + before[1] + 3 - cover_start)
	return result

#the text box: groups of text lines (clusters), the area to hide and the
#text-free rows used to hide it (repeated vertically). keep_out areas are
#ignored when looking for text, and never covered (see KoreanCardOverlay)
#frame_components (side schemes): ink touching the left, right or bottom
#border of the scanned area is the card's frame, decoration or art reaching
#into the panel (the dark corner at the threat value, cracks, a gun...),
#never text: printed text is always inside the panel, away from its border.
#Those pixels are left out when looking for text and are never covered
#(their rects are returned as "frame"); the background rows used to hide
#the text are still chosen with all the ink (frame included), so they never
#hold a piece of frame.
#graphic_min_rows: a run of that many ink rows without an empty row is a
#picture (text lines are at most ~13 rows); the runs next to it within its
#width are part of it (e.g. the bar under the acceleration icon), wider runs
#are text lines
#P10: see ink_runs in _analyze_text_box
const RUN_SIDE_SKIP := 0.15
static func _analyze_text_box(image: Image, k: Vector2, spec: Dictionary) -> Dictionary:
	var region: Rect2 = spec["region"]
	var cols = spec["ink_columns"]
	var keep_out = spec.get("keep_out", [])
	#below_graphic_left: under the picture the text starts further left
	#(the panel's frame is slanted): the text there is looked for, and
	#hidden, from this column
	var below_left = spec.get("below_graphic_left", cols.x)
	#rule_lines: the printed line between a card's ability and its boost
	#ability (<hr /> in the card data): never text, never covered
	var rules = _find_rule_lines(image, k, spec) if spec.get("rule_lines", false) else []
	var frame = {}
	if spec.get("frame_components", false):
		var scan_left = min(cols.x, below_left)
		#frame_scan_left: the scan starts on the panel's own left frame (text
		#starting next to the scan's border would be taken for frame)
		scan_left = min(scan_left, spec.get("frame_scan_left", scan_left))
		#frame_scan_bottom: last row of that scan, in the frame's bottom band
		#(the band is then its bottom border: a letter just above it is not)
		var scan_bottom = spec.get("frame_scan_bottom", region.end.y - 1)
		#frame_scan_top: first row of that scan (default: the region's top),
		#for frames whose border only reaches into the bottom of the region
		#(the art and the traits line above are never taken for frame)
		var scan_top = spec.get("frame_scan_top", region.position.y)
		#a rule line reaching the scanned area's border is not frame
		frame = _border_components(image, k, Rect2(scan_left, scan_top, cols.y - scan_left + 1, scan_bottom - scan_top + 1), spec["ink"], keep_out + _grown(rules, 1), spec.get("frame_connect_faint", false), spec.get("frame_connect_faint_bottom", 100000), spec.get("frame_outside_check", false))
		#UI 4-3-5d: frame_interior_guard (main schemes): frame pixels well
		#inside the text columns are letters joined to the frame (16084b: the
		#whole text became one frame part, never covered, the English stayed
		#under the Korean; the checker passed it). Then no safe measurement
		if spec.get("frame_interior_guard", 0) > 0:
			var inside = 0
			for p in frame:
				if p.x >= cols.x + 6 and p.x <= cols.y - 12 and p.y >= region.position.y + 4 and p.y < region.end.y - 6:
					inside += 1
			if inside > spec["frame_interior_guard"]:
				return {"error": "%d frame pixels inside the text columns: letters joined to the frame (they would stay)" % inside}
	var ink_rows = []
	for y in range(int(region.position.y), int(region.end.y)):
		var count = 0
		for x in range(int(cols.x), int(cols.y) + 1):
			if _is_text_ink(image, k, x, y, spec["ink"], keep_out, frame):
				count += 1
		ink_rows.append(count > 0)
	var y0 = region.position.y
	#the rule rows are not text: they also separate the paragraphs
	for r in rules:
		for y in range(int(r.position.y - y0), int(r.end.y - y0)):
			ink_rows[y] = false
	#UI 4-3-5a: ink rows touching a rule line, at most RULE_EDGE_MAX_ROWS
	#and then a blank row, are the line's anti-aliased edge (Android
	#Efficiency 144A / 144C: one faint row under RULE_MIN_FILL was taken for
	#the first row of the boost text, so no paragraph was found under the
	#line). Text lines are 6+ rows high: never taken for an edge
	for r in rules:
		for step in [-1, 1]:
			var start = int(r.position.y - y0) - 1 if step < 0 else int(r.end.y - y0)
			var edge = []
			var y = start
			while y >= 0 and y < ink_rows.size() and ink_rows[y] and edge.size() <= RULE_EDGE_MAX_ROWS:
				edge.append(y)
				y += step
			if edge and edge.size() <= RULE_EDGE_MAX_ROWS and y >= 0 and y < ink_rows.size() and !ink_rows[y]:
				for e in edge:
					ink_rows[e] = false
	var graphic_rows = spec.get("graphic_min_rows", 0)
	var graphics = []
	if graphic_rows > 0:
		var found = _find_graphics(image, k, spec, ink_rows, frame, graphic_rows)
		if found.has("error"):
			return found
		graphics = found["graphics"]
		#the picture rows are not text: they also separate the paragraphs
		for g in graphics:
			for y in range(int(g.position.y - y0), int(g.end.y - y0)):
				ink_rows[y] = false
	#clusters = paragraphs: lines of a paragraph are 6-7 rows apart, while
	#traits / ability / flavor are 10+ rows apart (measured on event cards;
	#frames with bigger text set paragraph_gap_rows)
	var gap_rows = spec.get("paragraph_gap_rows", 8)
	var first_gap_rows = spec.get("first_paragraph_gap_rows", gap_rows)
	var clusters = []
	var start = -1
	var last_ink = -100
	for i in ink_rows.size():
		if ink_rows[i]:
			if start < 0:
				start = i
			elif i - last_ink > (first_gap_rows if clusters.empty() else gap_rows):
				clusters.append(Vector2(start, last_ink))
				start = i
			last_ink = i
	if start >= 0:
		clusters.append(Vector2(start, last_ink))
	#UI 4-3-5d/e (P10): the text lines (runs of ink rows, card rows, last row
	#included): the overlay tells merged paragraphs apart with them (the
	#traits line printed close to the first ability paragraph)
	#Measured on the central columns (RUN_SIDE_SKIP of the text columns left
	#out on each side): the panel's own border and corner cracks inside the
	#text columns (minions, villains: u 14, 16118 16071) joined every row
	#into one "line". A line too short to reach them is missed: fewer lines,
	#never more
	var ink_runs = []
	var run_x0 = int(cols.x + (cols.y - cols.x) * RUN_SIDE_SKIP)
	var run_x1 = int(cols.y - (cols.y - cols.x) * RUN_SIDE_SKIP)
	var central = []
	for i in ink_rows.size():
		var any = false
		if ink_rows[i]:
			for x in range(run_x0, run_x1 + 1):
				if _is_text_ink(image, k, x, y0 + i, spec["ink"], keep_out, frame):
					any = true
					break
		central.append(any)
	for r in _runs(central):
		if r[2]:
			ink_runs.append(Vector2(y0 + r[0], y0 + r[1]))
	if !clusters and !graphics:
		return {"error": "no text found"}
	var result_clusters = []
	#UI 4-3-4b: each cluster's extent with its faint ends (a small period,
	#anti-aliased letter ends lighter than ink): what the covers must hide
	var cover_clusters = []
	#UI 4-3-5d (side schemes): slant_check_left: the panel's left frame is
	#slanted and the English lines follow it (low lines start at u ~196, the
	#covers at the region's left, u 202: their first letters can stay, 21184b,
	#40033, 01180). Detection only (moving the covers made 40 cards fail the
	#frame test): ink there with paper between it and the frame is reported
	#("slant_ink"), the card then needs a visual review
	var slant_left = spec.get("slant_check_left", -1)
	var slanted = false
	var touch_inpaint = false
	for c in clusters:
		#under a picture: from below_graphic_left
		var below_a_picture = false
		for g in graphics:
			if y0 + c.x > g.end.y:
				below_a_picture = true
		#horizontal extent of each cluster (to center the traits line)
		var min_x = 9999
		var max_x = -1
		var first_col = below_left if below_a_picture else cols.x
		if slant_left >= 0 and !below_a_picture and !slanted:
			for y in range(int(c.x), int(c.y) + 1):
				if slanted:
					break
				for x in range(int(slant_left) + 2, int(region.position.x) + 1):
					if !_is_text_ink(image, k, x, y0 + y, spec["ink"], keep_out, frame):
						continue
					#paper between it and the frame: a letter, not the frame
					for x2 in range(x - 1, int(slant_left) - 3, -1):
						if _is_ink(image, k, x2, y0 + y, "light"):
							slanted = true
							break
					break
		for y in range(int(c.x), int(c.y) + 1):
			for x in range(int(first_col), int(cols.y) + 1):
				if _is_text_ink(image, k, x, y0 + y, spec["ink"], keep_out, frame):
					min_x = min(min_x, x)
					max_x = max(max_x, x)
		#ignore specks (frame corners...). min_text_rows: a group of ink
		#lower than a line of text (e.g. a piece of a crack) is not text
		if max_x - min_x < 4 or c.y - c.x + 1 < spec.get("min_text_rows", 0):
			continue
		var rect = Rect2(min_x, y0 + c.x, max_x - min_x + 1, c.y - c.x + 1)
		#a letter touching the frame or the art belongs to its component: it
		#would stay half hidden. Frame pixels inside a text line (or within a
		#word gap of it) on the same row: the text box is kept in English
		if frame:
			var touching = _frame_in_lines(image, k, spec, rect, frame, keep_out)
			if touching:
				#P11 (inpaint_fallback only): the letters are taken out pixel by
				#pixel, the frame and the art beside them stay (see
				#KoreanCardOverlay._restore_holes)
				if !spec.get("inpaint_fallback", false):
					return {"error": "text touches the frame or the art at (u %d, v %d)" % [touching.x, touching.y]}
				touch_inpaint = true
		result_clusters.append(rect)
		cover_clusters.append(_faint_extent(image, k, rect, first_col, cols.y, spec["ink"], keep_out, frame, int(spec.get("faint_reach", FAINT_REACH))))
	#UI 4-3-5d (R2): outside_text_check: English the covers can't reach is
	#refused, not left (21098b "om this", 27101b and 60151b: the defeat line
	#under the region; the analysis passed them). right: a text line whose ink
	#reaches the last scanned column goes on past it. below_to: rows under
	#the region, on its first below_width columns, with ink on paper (3+ ink,
	#40%+ paper) for 5+ rows: a line of text
	var outside = spec.get("outside_text_check", {})
	if outside:
		#a line reaching the last scanned column goes on past it when the 8
		#columns after it have ink on paper (not the frame or the art)
		for rect in result_clusters:
			if rect.end.x - 1 < cols.y - 1:
				continue
			var ink = 0
			var paper = 0
			for y in range(int(rect.position.y), int(rect.end.y)):
				for x in range(int(cols.y) + 1, int(cols.y) + 9):
					if _is_ink(image, k, x, y, "dark", keep_out):
						ink += 1
					elif _is_ink(image, k, x, y, "light"):
						paper += 1
			if ink >= 4 and paper >= rect.size.y * 8 * 0.3:
				return {"error": "text goes on past the last scanned column (u %d, v %d): English would stay past the cover" % [cols.y, rect.position.y]}
		var run = 0
		var below_to = int(outside.get("below_to", 0))
		#at least 12 rows under the region, never past the frame scan's
		#bottom (the regions were made taller than below_to: the check
		#scanned nothing, 27101a's last English line stayed under the
		#narrow fallback region)
		below_to = max(below_to, int(region.end.y) + 12)
		if spec.has("frame_scan_bottom"):
			below_to = min(below_to, int(spec["frame_scan_bottom"]))
		var below_width = int(outside.get("below_width", 100))
		for y in range(int(region.end.y), below_to + 1):
			var ink = 0
			var paper = 0
			var first_ink = -1
			for x in range(int(cols.x), int(cols.x) + below_width):
				if _is_ink(image, k, x, y, "dark", keep_out):
					ink += 1
					if first_ink < 0:
						first_ink = x
				elif _is_ink(image, k, x, y, "light"):
					paper += 1
			#a line of the text starts at its left margin (the set name bar
			#under the panel starts further right: 04079b, 16092b...)
			var line = ink >= 3 and paper >= below_width * 0.4 and first_ink >= 0 and first_ink <= int(cols.x) + 12
			run = run + 1 if line else 0
			if run >= 5:
				return {"error": "English text under the region (v %d): it would stay" % (y - 4)}
	#UI 4-3-5a, one card only (CARD_OVERRIDES): rows under the last line
	#hidden too (01039: the faint descender of its last line's "p" stayed
	#as a dot under the Korean text)
	var extra_bottom = int(spec.get("cover_extra_bottom_rows", 0))
	if extra_bottom > 0 and result_clusters:
		var last = result_clusters.size() - 1
		result_clusters[last] = result_clusters[last].grow_individual(0, 0, 0, extra_bottom)
		cover_clusters[last] = cover_clusters[last].grow_individual(0, 0, 0, extra_bottom)
	#last text or picture row (the background rows are looked for under it)
	var last_row = clusters.back().y if clusters else -1
	for g in graphics:
		last_row = max(last_row, g.end.y - 1 - y0)
	#text-free rows (2 rows margin around the text, for anti-aliasing):
	#the longest run below the text, else the longest anywhere.
	#source_full_width: the rows must also be clean outside ink_columns,
	#over the whole region (the cover's width: e.g. a frame line next to
	#the text would be repeated over the text)
	#(from below_graphic_left when there is text under a picture: the
	#cover there starts at that column)
	var left2 = min(region.position.x, below_left) if graphics else region.position.x
	var source_ink = ink_rows
	#source_skip_frame_columns (UI 4-3-4b): columns where the frame runs down
	#the whole region (a border line inside the box: the newer attachment
	#frames) are left out of that check. They are frame on (nearly) every
	#row, so never covered (holes): repeating them changes nothing
	var skip_columns = {}
	if spec.get("source_skip_frame_columns", false) and frame:
		var per_column = {}
		for p in frame:
			if p.y >= region.position.y and p.y < region.end.y:
				per_column[int(p.x)] = per_column.get(int(p.x), 0) + 1
		for x in per_column:
			if per_column[x] >= region.size.y * 0.9:
				for dx in [-1, 0, 1]:
					skip_columns[x + dx] = true
	if spec.get("source_full_width", false):
		source_ink = []
		for y in range(int(region.position.y), int(region.end.y)):
			var any = false
			#source_right: last column of that check (default: the region's)
			for x in range(int(left2), int(min(region.end.x, spec.get("source_right", region.end.x - 1) + 1))):
				if skip_columns.has(x):
					continue
				if _is_ink(image, k, x, y, spec["ink"], keep_out):
					any = true
					break
			source_ink.append(any)
	#rule rows are no text (see above), but never a background to repeat
	if rules:
		source_ink = source_ink.duplicate()
		for r in _grown(rules, 1):
			for y in range(int(r.position.y - y0), int(r.end.y - y0)):
				if y >= 0 and y < source_ink.size():
					source_ink[y] = true
	#source_avoid_frame (UI 4-3-5d, main schemes): rows where a frame part
	#reaches into the text's columns (the set band under the panel, 27064b
	#v 256-273 at u 80-217) are no background: frame parts are never ink, so
	#they were picked and repeated over the text as dark stripes
	var source_ink_plain = source_ink
	if spec.get("source_avoid_frame", false) and frame and clusters:
		var text_x0 = INF
		var text_x1 = -INF
		#(the covers' columns: the text's, widened by the faint ends and the
		#margin; 21074b: the threat box's corner at u 211-226 was repeated
		#as dark notches along the panel's right edge)
		for c in cover_clusters:
			text_x0 = min(text_x0, c.position.x - 4)
			text_x1 = max(text_x1, c.end.x + 4)
		source_ink = source_ink.duplicate()
		for r in _frame_parts(frame):
			if r.end.x > text_x0 and r.position.x < text_x1:
				for y in range(int(r.position.y - y0) - 1, int(r.end.y - y0) + 1):
					if y >= 0 and y < source_ink.size():
						source_ink[y] = true
	#UI 4-3-4b: rows with faint marks (lighter than ink: JPEG ringing of the
	#letters, pieces of icons or frame) are avoided when possible: repeated
	#over the text they showed as dotted lines (01005) or dark specks
	var best = _pick_source_rows(image, k, spec, source_ink, left2, region, cols, y0, keep_out, last_row)
	#no text-free rows away from the frame: as before UI 4-3-5d (frame rows;
	#their paper is drawn only, see KoreanCardOverlay._paper_columns)
	if best.y - best.x < 4 and source_ink_plain != source_ink:
		best = _pick_source_rows(image, k, spec, source_ink_plain, left2, region, cols, y0, keep_out, last_row)
	#UI 4-3-5a, one card only (CARD_OVERRIDES): source_rows (card rows) of
	#the background repeated over the text, measured on that card (01046:
	#the rows found between its paragraphs held the faint descenders of the
	#line above, repeated as two dotted vertical lines)
	if spec.has("source_rows"):
		best = spec["source_rows"] - Vector2(y0, y0)
	if !result_clusters and !graphics:
		return {"error": "no text found"}
	#P11: inpaint_fallback (set by KoreanCardOverlay.compute_plan only when
	#every other way failed): no rows to repeat over the text: the English
	#letters are taken out pixel by pixel instead (the overlay's local
	#restoration, see KoreanCardOverlay._restored_patch). The rest of the
	#analysis (paragraphs, frame, text outside the region) is unchanged
	var inpaint = touch_inpaint
	if best.y - best.x < 4 and !inpaint:
		if !spec.get("inpaint_fallback", false):
			return {"error": "no text-free rows to hide the text with"}
		inpaint = true
	#slant_cover: then the covers start at slant_check_left (drawn on the
	#paper only: the slanted frame is kept); the text and frame tests are
	#unchanged
	var slant_cover = slanted and spec.get("slant_cover", false)
	if slant_cover:
		left2 = min(left2, slant_left)
	var row_levels = _row_levels(image, k, region, cols, spec["ink"], keep_out)
	#UI 4-3-5b: the paper of each row, and the covers widened to all the
	#text of their rows (see _paper_spans)
	var paper_spans = []
	if spec["ink"] == "dark" and !spec.get("no_paper_spans", false) and !inpaint:
		var paper = _paper_spans(image, k, region, left2, row_levels, cover_clusters,
				_paper_colour(image, k, Vector2(y0 + best.x, y0 + best.y), cols, keep_out))
		paper_spans = paper["spans"]
		for ci in cover_clusters.size():
			var c: Rect2 = cover_clusters[ci]
			var x0 = c.position.x
			var x1 = c.end.x
			for y in range(int(c.position.y), int(c.end.y)):
				var t: Vector2 = paper["text"][int(y - region.position.y)] if y >= region.position.y and y < region.end.y else Vector2(INF, -INF)
				if t.y >= t.x:
					x0 = min(x0, t.x)
					x1 = max(x1, t.y + 1)
			cover_clusters[ci] = Rect2(x0, c.position.y, x1 - x0, c.size.y)
		#UI 4-3-5d: source rows without paper (span not found: the panel's
		#bottom border, 16084b v 261-263) draw nothing where they are
		#repeated (KoreanCardOverlay._paper_columns): the English stayed
		#visible in stripes. The longest run of source rows with paper is kept
		var ok = []
		for y in range(int(best.x), int(best.y)):
			var i = int(y0 + y - region.position.y)
			ok.append(i >= 0 and i < paper_spans.size() and paper_spans[i].y - paper_spans[i].x >= 20)
		var keep = []
		for r in _runs(ok):
			if r[2] and (!keep or r[1] - r[0] > keep[1] - keep[0]):
				keep = r
		if !keep or keep[1] - keep[0] + 1 < 4:
			if !spec.get("inpaint_fallback", false):
				return {"error": "no text-free rows with paper to hide the text with"}
			inpaint = true
			paper_spans = []
		else:
			best = Vector2(best.x + keep[0], best.x + keep[1] + 1)
	return {
		"clusters": result_clusters,
		"cover_clusters": cover_clusters,
		"graphics": graphics,
		"source_rows": Vector2(y0 + best.x, y0 + best.y),
		"left": slant_left if slant_cover else region.position.x,
		"width": region.end.x - slant_left if slant_cover else region.size.x,
		#see slant_check_left
		"slant_ink": slanted,
		#left of the cover under a picture (see below_graphic_left)
		"left2": left2,
		"keep_out": keep_out,
		#how the source rows are repeated (see KoreanCardOverlay._cover_rows)
		"source_mirror": spec.get("source_mirror", false),
		#rule lines (rule_lines), top to bottom
		"rules": rules,
		#frame_components: the frame pixels (never covered, 1 unit margin)
		#and the bounding box of each frame part (diagnostics, text limits)
		"frame": _frame_rects(frame),
		"frame_parts": _frame_parts(frame),
		#background brightness of each region row (see _row_levels)
		"row_levels": row_levels,
		"levels_top": y0,
		#UI 4-3-5b: the paper of each region row (see _paper_spans)
		"paper_spans": paper_spans,
		#P10: see ink_runs above
		"ink_runs": ink_runs,
		#P11: the text is taken out by local restoration (no source rows, or
		#letters touching the frame: touching)
		"inpaint": inpaint,
		"touching": touch_inpaint,
	}

#UI 4-3-5b: the covers stay on the box's paper. Each region row: the first
#and last column of its paper, from each side the first PAPER_RUN paper
#columns in a row (scanned from the box's edges to its middle). The frame
#of many boxes is slanted or rounded, or crosses the region (its top border,
#a corner next to an icon): a cover drawn over it repeated the frame lines
#of its source rows (a staircase, stripes, a white notch). Seen on the
#enlarged card (closeup, card zoom), hardly at the card's size.
#Vector2(first, last); Vector2(1, 0) (empty): no paper (a frame row)
#Dark ink only. Paper: the colour of the box's own background (the mean of
#the text-free source rows, made as light as the row: _row_levels), within
#PAPER_MAX_DIFF on each channel (white, cream or pink boxes alike)
#The English text is always hidden: a row's span always holds that row's
#text (the pixels of a cover cluster that are not paper and not coloured:
#ink and its anti-aliased edges; beside it, letter ink: TEXT_REACH), TEXT_GUARD
#rows and columns around it.
#Text close to the box's edge (01138b) was left partly visible without it.
#"text": that text's first and last column on each row (the cover clusters
#are widened to it: letters starting left of ink_columns, 01006, 01026)
const PAPER_RUN := 3
const SPAN_SMOOTH_ROWS := 7
const PAPER_MAX_DIFF := 0.25
const TEXT_MAX_SATURATION := 0.35
const TEXT_GUARD := 2
#beside each cluster (covers reach COVER_MARGIN + COVER_FEATHER past it):
#pixels as dark as letter ink are text too
const TEXT_REACH := 7
const TEXT_REACH_INK := 0.45

#UI 4-3-5d: the text-free rows repeated over the text (faint-free rows when
#long enough), from the rows flagged in source_ink
static func _pick_source_rows(image: Image, k: Vector2, spec: Dictionary, source_ink: Array, left2: float, region: Rect2, cols: Vector2, y0: float, keep_out: Array, last_row) -> Vector2:
	var faint_ink = source_ink.duplicate()
	var faint_left = left2 if spec.get("source_full_width", false) else cols.x
	var faint_right = region.end.x - 1 if spec.get("source_full_width", false) else cols.y
	for i in faint_ink.size():
		if faint_ink[i]:
			continue
		for x in range(int(faint_left), int(faint_right) + 1):
			if _is_faint(image, k, x, y0 + i, spec["ink"], keep_out):
				faint_ink[i] = true
				break
	var best = Vector2(-1, -1)
	for flags in [faint_ink, source_ink]:
		best = _best_source_rows(flags, last_row, keep_out, y0, max(4, spec.get("min_source_rows", 0)))
		#faint-free rows: only when long enough not to be repeated too often
		if best.y - best.x >= max(SOURCE_MIN_CLEAN_ROWS, spec.get("min_source_rows", 0)):
			break
	return best

static func _paper_spans(image: Image, k: Vector2, region: Rect2, left: float, levels: Array, cover_clusters: Array, paper: Color) -> Dictionary:
	var spans = []
	var middle = int(region.position.x + region.size.x / 2.0)
	var paper_lum = (paper.r + paper.g + paper.b) / 3.0
	var expected = []
	for i in int(region.size.y):
		var level = levels[i] if i < levels.size() and levels[i] > 0 else paper_lum
		var g = level / paper_lum if paper_lum > 0 else 1.0
		expected.append(Color(paper.r * g, paper.g * g, paper.b * g))
	for i in int(region.size.y):
		var y = region.position.y + i
		var first = -1
		var run = 0
		for x in range(int(left), middle + 1):
			run = run + 1 if _is_paper(image, k, x, y, expected[i]) else 0
			if run == PAPER_RUN:
				first = x - PAPER_RUN + 1
				break
		var last = -1
		run = 0
		for x in range(int(region.end.x) - 1, middle - 1, -1):
			run = run + 1 if _is_paper(image, k, x, y, expected[i]) else 0
			if run == PAPER_RUN:
				last = x + PAPER_RUN - 1
				break
		spans.append(Vector2(first, last) if first >= 0 and last >= 0 else Vector2(1, 0))
	#the paper's edges smoothed (median of SPAN_SMOOTH_ROWS rows): the light
	#rays of the hero boxes made them jump from row to row (a ragged edge)
	var raw = spans.duplicate()
	for i in raw.size():
		if raw[i].y < raw[i].x:
			continue
		var xs = []
		var ys = []
		for j in range(max(0, i - SPAN_SMOOTH_ROWS / 2), min(raw.size(), i + SPAN_SMOOTH_ROWS / 2 + 1)):
			if raw[j].y >= raw[j].x:
				xs.append(raw[j].x)
				ys.append(raw[j].y)
		xs.sort()
		ys.sort()
		spans[i] = Vector2(xs[xs.size() / 2], ys[ys.size() / 2])
	#the text of each row (see above)
	var text = []
	for i in spans.size():
		text.append(Vector2(INF, -INF))
	for c in cover_clusters:
		for y in range(int(c.position.y), int(c.end.y)):
			var i = int(y - region.position.y)
			if i < 0 or i >= spans.size():
				continue
			for x in range(int(c.position.x) - TEXT_REACH, int(c.end.x) + TEXT_REACH):
				if _is_paper(image, k, x, y, expected[i]):
					continue
				var px = image.get_pixel(int(x * k.x), int(y * k.y))
				var top = max(px.r, max(px.g, px.b))
				if top > 0.0 and (top - min(px.r, min(px.g, px.b))) / top > TEXT_MAX_SATURATION:
					continue
				#beside the cluster: letter ink only (an edge of a letter left
				#out of the ink columns, 01006), never the grey frame border
				var inside = x >= c.position.x and x < c.end.x
				if !inside and (px.r + px.g + px.b) / 3.0 >= TEXT_REACH_INK:
					continue
				text[i] = Vector2(min(text[i].x, x), max(text[i].y, x))
	for i in spans.size():
		var t = Vector2(INF, -INF)
		for j in range(max(0, i - TEXT_GUARD), min(spans.size(), i + TEXT_GUARD + 1)):
			t = Vector2(min(t.x, text[j].x), max(t.y, text[j].y))
		if t.y < t.x:
			continue
		var span: Vector2 = spans[i]
		if span.y < span.x:
			spans[i] = Vector2(t.x - TEXT_GUARD, t.y + TEXT_GUARD)
		else:
			spans[i] = Vector2(min(span.x, t.x - TEXT_GUARD), max(span.y, t.y + TEXT_GUARD))
	return {"spans": spans, "text": text}

static func _is_paper(image: Image, k: Vector2, x: int, y: float, expected: Color) -> bool:
	var c = image.get_pixel(int(x * k.x), int(y * k.y))
	return abs(c.r - expected.r) <= PAPER_MAX_DIFF and abs(c.g - expected.g) <= PAPER_MAX_DIFF 			and abs(c.b - expected.b) <= PAPER_MAX_DIFF

#mean colour of the text-free source rows (the paper repeated by the covers)
static func _paper_colour(image: Image, k: Vector2, rows: Vector2, cols: Vector2, keep_out: Array) -> Color:
	var total = Color(0, 0, 0)
	var n = 0
	for y in range(int(rows.x), int(rows.y) + 1):
		for x in range(int(cols.x), int(cols.y) + 1):
			var skip = false
			for r in keep_out:
				if r.has_point(Vector2(x, y)):
					skip = true
					break
			if skip:
				continue
			var c = image.get_pixel(int(x * k.x), int(y * k.y))
			total = Color(total.r + c.r, total.g + c.g, total.b + c.b)
			n += 1
	return Color(total.r / n, total.g / n, total.b / n) if n else Color(1, 1, 1)

#a cluster widened by the faint pixels right next to it (at most
#FAINT_REACH units left and right of its ink, inside the scanned columns,
#never frame or keep_out)
const FAINT_REACH := 6
#_border_components(connect_faint): longest gap of faint pixels bridged
const FAINT_BRIDGE := 3
#reach: how far (columns) from the ink a faint mark still belongs to the line
#(FAINT_REACH; a card can ask for more: faint_reach in CARD_OVERRIDES)
static func _faint_extent(image: Image, k: Vector2, rect: Rect2, first_col: float, last_col: float, ink: String, keep_out: Array, frame: Dictionary, reach_limit := FAINT_REACH) -> Rect2:
	var x0 = rect.position.x
	var x1 = rect.end.x - 1
	for dir in [-1, 1]:
		var edge = x0 if dir < 0 else x1
		var x = edge + dir
		var reach = edge
		while abs(x - edge) <= reach_limit and x >= first_col and x <= last_col:
			for y in range(int(rect.position.y) - 1, int(rect.end.y) + 1):
				if frame.has(Vector2(x, y)):
					continue
				if _is_faint(image, k, x, y, ink, keep_out):
					reach = x
					break
			x += dir
		if dir < 0:
			x0 = reach
		else:
			x1 = reach
	return Rect2(x0, rect.position.y, x1 - x0 + 1, rect.size.y)

#UI 4-3-4b: background rows used to hide the text
#- a run of text-free rows keeps SOURCE_MARGIN rows away from the text when
#  it stays long enough (2 at least, as before: anti-aliasing)
#- the rows under the text first (away from the letters); a keep_out area
#  (hero icon at the box's bottom corner...) no longer rules out a run: the
#  run is cut above (or under) it. Before, the rows under an event's flavor
#  were refused for the icon and the few rows between two paragraphs were
#  repeated instead (01005: dotted lines from the letters' JPEG ringing)
const SOURCE_MARGIN := 3
#faint-free rows are used when at least this long, else the rows of before
const SOURCE_MIN_CLEAN_ROWS := 8
static func _best_source_rows(flags: Array, last_row: int, keep_out: Array, y0: float, min_rows: int) -> Vector2:
	var runs = []
	var run_start = -1
	for i in flags.size() + 1:
		var clean = i < flags.size() and !flags[i]
		if clean and run_start < 0:
			run_start = i
		elif !clean and run_start >= 0:
			var r = Vector2(run_start + 2, i - 2)
			var wide = Vector2(run_start + SOURCE_MARGIN, i - 1 - SOURCE_MARGIN)
			if wide.y - wide.x >= SOURCE_MIN_CLEAN_ROWS:
				r = wide
			runs.append(_source_run_without_keep_out(r, keep_out, y0))
			run_start = -1
	var best = Vector2(-1, -1)
	for below_only in [true, false]:
		for r in runs:
			if r.y - r.x < 0 or (below_only and r.x <= last_row):
				continue
			if r.y - r.x > best.y - best.x:
				best = r
		#min_rows (min_source_rows): rows under the text fewer than that are
		#a thin strip (e.g. at a darker panel bottom) repeated many times:
		#the longest text-free rows anywhere are used instead
		if best.y - best.x >= min_rows:
			break
	return best

#a run of rows (relative to y0) cut so that it doesn't cross a keep_out
#area (2 rows margin): its longer part. Vector2(-1, -2) if nothing is left
static func _source_run_without_keep_out(r: Vector2, keep_out: Array, y0: float) -> Vector2:
	for ko in keep_out:
		var top = ko.position.y - y0
		var bottom = ko.end.y - y0
		if r.y < top - 2 or r.x > bottom + 1:
			continue
		var above = Vector2(r.x, min(r.y, top - 3))
		var below = Vector2(max(r.x, bottom + 2), r.y)
		r = above if above.y - above.x >= below.y - below.x else below
		if r.y < r.x:
			return Vector2(-1, -2)
	return r

#lighter than ink but clearly not the box's background (dark ink: a box of
#light colours; light ink: a dark box)
const FAINT_DARK := 0.62
const FAINT_LIGHT := 0.55
static func _is_faint(image: Image, k: Vector2, x: float, y: float, ink: String, keep_out := []) -> bool:
	for r in keep_out:
		if r.has_point(Vector2(x, y)):
			return false
	var c = image.get_pixel(int(x * k.x), int(y * k.y))
	var lum = (c.r + c.g + c.b) / 3.0
	if ink == "light":
		return lum > FAINT_LIGHT
	return lum < FAINT_DARK

#UI 4-3-4b: background brightness of each row of the region (mean over the
#ink columns), measured on rows 2+ rows away from any ink and interpolated
#over the text rows. The covers scale the repeated rows' brightness to the
#rows they are drawn over (KoreanCardOverlay._cover_rows): boxes shaded at
#the top (resources, under the tag) or getting darker downwards no longer
#show a lighter (or darker) patch where the text was (60057, 12021)
static func _row_levels(image: Image, k: Vector2, region: Rect2, cols: Vector2, ink: String, keep_out: Array) -> Array:
	var n = int(region.size.y)
	var means = []
	var dirty = []
	for i in n:
		var y = region.position.y + i
		var total = 0.0
		var count = 0
		var has_ink = false
		for x in range(int(cols.x), int(cols.y) + 1):
			var skip = false
			for r in keep_out:
				if r.has_point(Vector2(x, y)):
					skip = true
					break
			if skip:
				continue
			var c = image.get_pixel(int(x * k.x), int(y * k.y))
			var lum = (c.r + c.g + c.b) / 3.0
			if (ink == "light" and lum > 0.72) or (ink != "light" and lum < 0.45):
				has_ink = true
			total += lum
			count += 1
		means.append(total / count if count else -1.0)
		dirty.append(has_ink or count == 0)
	var levels = []
	for i in n:
		var clean = true
		for j in range(max(0, i - 2), min(n, i + 3)):
			if dirty[j]:
				clean = false
				break
		levels.append(means[i] if clean else -1.0)
	#interpolated over the unknown rows (nearest at both ends)
	var prev = -1
	for i in n + 1:
		if i < n and levels[i] < 0:
			continue
		if prev < 0 and i < n:
			for j in range(0, i):
				levels[j] = levels[i]
		elif prev >= 0 and i == n:
			for j in range(prev + 1, n):
				levels[j] = levels[prev]
		elif prev >= 0:
			for j in range(prev + 1, i):
				levels[j] = lerp(levels[prev], levels[i], float(j - prev) / float(i - prev))
		if i < n:
			prev = i
	return levels

#the rule lines of a text box: runs of at most RULE_MAX_ROWS rows whose ink
#covers at least RULE_MIN_FILL of ink_columns (a line of text: at most ~1/3,
#measured on treacheries; the line under Sweeping Swoop's rules text: 96%),
#as Rect2 (first to last ink column, rows), top to bottom
const RULE_MIN_FILL := 0.7
const RULE_MAX_ROWS := 3
#ink rows next to a rule line, at most this many, can be the line's edge
const RULE_EDGE_MAX_ROWS := 2
static func _find_rule_lines(image: Image, k: Vector2, spec: Dictionary) -> Array:
	var region: Rect2 = spec["region"]
	var cols = spec["ink_columns"]
	var keep_out = spec.get("keep_out", [])
	var width = cols.y - cols.x + 1
	var full = []
	var extents = []
	#UI 4-3-5d (R5): the line's ink with faint pixels too, per row (thin lines
	#printed slightly slanted or anti-aliased: 16086's line is dark on the
	#left of one row and on the right of the next, 16132's 61% dark + faint)
	var line_ink = []
	for y in range(int(region.position.y), int(region.end.y)):
		var count = 0
		var first = -1
		var last = -1
		var row = []
		for x in range(int(cols.x), int(cols.y) + 1):
			if _is_ink(image, k, x, y, spec["ink"], keep_out):
				count += 1
				if first < 0:
					first = x
				last = x
			row.append(_is_faint(image, k, x, y, spec["ink"], keep_out))
		full.append(count >= width * RULE_MIN_FILL)
		extents.append(Vector2(first, last))
		line_ink.append(row)
	#a row is also a line's when it has a long unbroken ink run itself (a
	#quarter of the width: text has word gaps) and, joined with a next row,
	#the ink fills RULE_MIN_FILL with an unbroken run of 60%
	var n = full.size()
	for i in n:
		if full[i] or _longest_true(line_ink[i]) < width * 0.25:
			continue
		for j in [i - 1, i + 1]:
			if j < 0 or j >= n:
				continue
			var joined = []
			for c in line_ink[i].size():
				joined.append(line_ink[i][c] or line_ink[j][c])
			if joined.count(true) >= width * RULE_MIN_FILL and _longest_true(joined) >= width * 0.6:
				full[i] = true
				var e = extents[i]
				for c in line_ink[i].size():
					if line_ink[i][c]:
						e = Vector2(cols.x + c if e.x < 0 else min(e.x, cols.x + c), max(e.y, cols.x + c))
				extents[i] = e
				break
		#P10: a line slanted over three rows (56151: v 320-322, each row a
		#third of it, two rows joined 180 of the 181 columns needed): the
		#rows above and under it too, each with its own long unbroken run
		#(text has word gaps: never three such rows in a row)
		if !full[i] and i > 0 and i < n - 1 and _longest_true(line_ink[i - 1]) >= width * 0.25 and _longest_true(line_ink[i + 1]) >= width * 0.25:
			var joined3 = []
			for c in line_ink[i].size():
				joined3.append(line_ink[i - 1][c] or line_ink[i][c] or line_ink[i + 1][c])
			if joined3.count(true) >= width * RULE_MIN_FILL and _longest_true(joined3) >= width * 0.6:
				full[i] = true
				var e3 = extents[i]
				for c in line_ink[i].size():
					if joined3[c]:
						e3 = Vector2(cols.x + c if e3.x < 0 else min(e3.x, cols.x + c), max(e3.y, cols.x + c))
				extents[i] = e3
	var result = []
	for r in _runs(full):
		if !r[2] or r[1] - r[0] + 1 > RULE_MAX_ROWS:
			continue
		var first = 9999
		var last = -1
		for i in range(r[0], r[1] + 1):
			first = min(first, extents[i].x)
			last = max(last, extents[i].y)
		#a rule line is between two parts of the text: text under it (the
		#panel's own bottom border, now seen with the faint pixels, has none:
		#21092)
		var below = 0
		for y in range(int(region.position.y) + r[1] + 3, int(region.end.y)):
			var ink = 0
			for x in range(int(cols.x), int(cols.y) + 1):
				if _is_ink(image, k, x, y, spec["ink"], keep_out):
					ink += 1
			if ink >= 3 and ink < width * RULE_MIN_FILL:
				below += 1
		if below < 3:
			continue
		#and text above it (the panel's slanted top border, seen with the
		#faint pixels, is a line with only text under it: 40158 v 242)
		var above = 0
		for y in range(int(region.position.y), int(region.position.y) + r[0] - 2):
			var ink = 0
			for x in range(int(cols.x), int(cols.y) + 1):
				if _is_ink(image, k, x, y, spec["ink"], keep_out):
					ink += 1
			if ink >= 3 and ink < width * RULE_MIN_FILL:
				above += 1
		if above < 3:
			continue
		result.append(Rect2(first, region.position.y + r[0], last - first + 1, r[1] - r[0] + 1))
	return result

static func _longest_true(flags: Array) -> int:
	var best = 0
	var run = 0
	for f in flags:
		run = run + 1 if f else 0
		best = max(best, run)
	return best

static func _grown(rects: Array, margin: float) -> Array:
	var result = []
	for r in rects:
		result.append(r.grow(margin))
	return result

static func _is_text_ink(image: Image, k: Vector2, x: int, y: int, ink: String, keep_out: Array, frame: Dictionary) -> bool:
	return !frame.has(Vector2(x, y)) and _is_ink(image, k, x, y, ink, keep_out)

#ink pixels (8-connected components) of area touching its left, right or
#bottom border: {Vector2(u, v): component index}
#connect_faint (template frame_connect_faint, UI 4-3-4b): the components also
#grow through faint pixels (_is_faint), so that thin decorations whose
#anti-aliased ends break up at the ink threshold (the cracks of the newer
#attachment frames, at the box's top right corner) stay one frame part,
#instead of their loose tips being taken for text
#outside_check (template frame_outside_check, UI 4-3-5d): a component is
#frame only where it goes on past the scanned area (the pixel just outside
#its border pixel is ink too): a letter of the last line merely reaching the
#area's left column or bottom row (13031 "the villain's" from u 26, 04035
#"a week." to v 375) has paper beyond it and stays text. "sides": only the
#left and right columns are checked so (upgrades: the box's own bottom
#border at v 385 has a gap under it, it stays frame)
static func _border_components(image: Image, k: Vector2, area: Rect2, ink: String, keep_out: Array, connect_faint := false, connect_faint_bottom := 100000, outside_check = false) -> Dictionary:
	var x0 = int(area.position.x)
	var x1 = int(area.end.x) - 1
	var y0 = int(area.position.y)
	var y1 = int(area.end.y) - 1
	var seen = {}
	var result = {}
	var index = 0
	#seeds: the pixels on the scanned area's border first, so that with
	#connect_faint the frame's components are grown before any other
	#(a letter near a crack can't take the crack's tip through faint pixels)
	var seeds = []
	if connect_faint:
		for y in range(y0, y1 + 1):
			seeds.append(Vector2(x0, y))
			seeds.append(Vector2(x1, y))
		for x in range(x0 + 1, x1):
			seeds.append(Vector2(x, y1))
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			seeds.append(Vector2(x, y))
	for p in seeds:
		if true:
			var x = int(p.x)
			var y = int(p.y)
			if seen.has(p) or !_is_ink(image, k, x, y, ink, keep_out):
				continue
			var component = [p]
			var stack = [p]
			seen[p] = true
			#faint pixels: [pixel, faint steps since the last ink pixel]
			var faint_steps = {p: 0}
			var on_border = false
			while stack:
				var q = stack.pop_back()
				if q.x == x0 or q.x == x1 or q.y == y1:
					if !outside_check:
						on_border = true
					elif (q.x == x0 and _is_ink(image, k, x0 - 1, q.y, ink)) or (q.x == x1 and _is_ink(image, k, x1 + 1, q.y, ink)):
						on_border = true
					elif q.y == y1 and (str(outside_check) == "sides" or _is_ink(image, k, q.x, y1 + 1, ink)):
						on_border = true
				for dy in [-1, 0, 1]:
					for dx in [-1, 0, 1]:
						var r = q + Vector2(dx, dy)
						if r.x < x0 or r.x > x1 or r.y < y0 or r.y > y1 or seen.has(r) or faint_steps.has(r):
							continue
						if _is_ink(image, k, r.x, r.y, ink, keep_out):
							seen[r] = true
							component.append(r)
							stack.append(r)
							faint_steps[r] = 0
						#a faint pixel only bridges a gap of up to
						#FAINT_BRIDGE pixels between two ink pixels: it is
						#not part of the component (a light shading along
						#the border doesn't make the frame part grow)
						#(faint pixels are only marked for this component: any
						#other may still cross them)
						elif connect_faint and r.y <= connect_faint_bottom and faint_steps.get(q, 0) < FAINT_BRIDGE and _is_faint(image, k, r.x, r.y, ink, keep_out):
							stack.append(r)
							faint_steps[r] = faint_steps.get(q, 0) + 1
						elif !connect_faint:
							seen[r] = true
			if on_border:
				for q in component:
					result[q] = index
				index += 1
	return result

#the pictures of a text box (see graphic_min_rows): [Rect2...], or an error
#for a tall block of ink wider than a picture (text lines too close?)
static func _find_graphics(image: Image, k: Vector2, spec: Dictionary, ink_rows: Array, frame: Dictionary, graphic_rows: int) -> Dictionary:
	var region: Rect2 = spec["region"]
	var cols = spec["ink_columns"]
	var keep_out = spec.get("keep_out", [])
	var y0 = int(region.position.y)
	var gap_rows = spec.get("paragraph_gap_rows", 8)
	var max_width = spec.get("graphic_max_width", 60)
	var runs = []
	for r in _runs(ink_rows):
		if r[2]:
			runs.append([r[0], r[1]])
	var graphics = []
	var used = {}
	for i in runs.size():
		if runs[i][1] - runs[i][0] + 1 < graphic_rows or used.has(i):
			continue
		var extent = _ink_extent(image, k, spec, runs[i], frame)
		if extent.y - extent.x + 1 > max_width and spec.get("graphic_soft", false):
			continue
		#graphic_soft: a picture between paragraphs is centred in the box
		if spec.get("graphic_soft", false) and abs((extent.x + extent.y) / 2.0 - region.position.x - region.size.x / 2.0) > region.size.x * 0.12:
			continue
		if extent.y - extent.x + 1 > max_width:
			return {"error": "a block of %d rows of ink, %d wide: too wide for a picture (text lines too close?)" % [runs[i][1] - runs[i][0] + 1, extent.y - extent.x + 1]}
		var top = runs[i][0]
		var bottom = runs[i][1]
		used[i] = true
		#neighbour runs (paragraph distance) inside the picture's width
		for direction in [-1, 1]:
			var j = i + direction
			while j >= 0 and j < runs.size() and !used.has(j):
				var gap = runs[j][0] - bottom - 1 if direction > 0 else top - runs[j][1] - 1
				if gap > gap_rows:
					break
				var e = _ink_extent(image, k, spec, runs[j], frame)
				if e.x < extent.x - 2 or e.y > extent.y + 2:
					break
				used[j] = true
				top = min(top, runs[j][0])
				bottom = max(bottom, runs[j][1])
				j += direction
		graphics.append(Rect2(extent.x, y0 + top, extent.y - extent.x + 1, bottom - top + 1))
	return {"graphics": graphics}

#first and last ink column (frame left out) of rows run[0]..run[1] of the
#text box region, as Vector2(first, last)
static func _ink_extent(image: Image, k: Vector2, spec: Dictionary, run: Array, frame: Dictionary) -> Vector2:
	var cols = spec["ink_columns"]
	var y0 = int(spec["region"].position.y)
	var first = 9999
	var last = -1
	for y in range(run[0], run[1] + 1):
		for x in range(int(cols.x), int(cols.y) + 1):
			if _is_text_ink(image, k, x, y0 + y, spec["ink"], spec.get("keep_out", []), frame):
				first = min(first, x)
				last = max(last, x)
	return Vector2(first, last)

#a frame pixel inside a text line, or within a word gap (4 units) of its
#ink on the same row: Vector2(u, v) of the first one, else null
static func _frame_in_lines(image: Image, k: Vector2, spec: Dictionary, rect: Rect2, frame: Dictionary, keep_out: Array):
	for y in range(int(rect.position.y), int(rect.end.y)):
		var first = 9999
		var last = -1
		for x in range(int(rect.position.x), int(rect.end.x)):
			if _is_text_ink(image, k, x, y, spec["ink"], keep_out, frame):
				first = min(first, x)
				last = max(last, x)
		if last < 0:
			continue
		#frame_text_gap (UI 4-3-4b): how close a frame part may come to a
		#line of text (default 4: a word gap; environments 1: their cracks
		#come close to the text, never touch it)
		var gap = spec.get("frame_text_gap", 4)
		for x in range(first - gap, last + gap + 1):
			if frame.has(Vector2(x, y)):
				return Vector2(x, y)
	return null

#frame pixels as rects with a 1 unit margin (anti-aliasing): the runs of
#each row, merged with the same run on the next rows
static func _frame_rects(frame: Dictionary) -> Array:
	var rows = {}
	for p in frame:
		if !rows.has(p.y):
			rows[p.y] = []
		rows[p.y].append(int(p.x))
	var ys = rows.keys()
	ys.sort()
	var open = {}
	var result = []
	for y in ys:
		var xs: Array = rows[y]
		xs.sort()
		var row_runs = []
		var a = xs[0]
		var b = xs[0]
		for n in range(1, xs.size()):
			var x = xs[n]
			if x == b + 1:
				b = x
			else:
				row_runs.append(Vector2(a, b))
				a = x
				b = x
		row_runs.append(Vector2(a, b))
		var next_open = {}
		for r in row_runs:
			if open.has(r) and open[r].end.y == y:
				var rect: Rect2 = open[r]
				rect.size.y += 1
				next_open[r] = rect
			else:
				next_open[r] = Rect2(r.x, y, r.y - r.x + 1, 1)
		for r in open:
			if !next_open.has(r):
				result.append(open[r])
		open = next_open
	for r in open:
		result.append(open[r])
	var with_margin = []
	for rect in result:
		with_margin.append(rect.grow(1))
	return with_margin

#bounding box of each frame part (component)
static func _frame_parts(frame: Dictionary) -> Array:
	var boxes = {}
	for p in frame:
		var i = frame[p]
		if !boxes.has(i):
			boxes[i] = Rect2(p, Vector2(1, 1))
		else:
			boxes[i] = boxes[i].expand(p).merge(Rect2(p, Vector2(1, 1)))
	return boxes.values()
