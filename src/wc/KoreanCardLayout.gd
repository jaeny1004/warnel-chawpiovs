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
const TYPE_TAG := {"region": Rect2(2, 57, 64, 13), "ink": "light"}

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
	"type_tag": {"region": Rect2(2, 42, 76, 12), "ink_rows": Vector2(43, 53), "ink": "light"},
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
	"type_tag": {"region": Rect2(2, 42, 76, 12), "ink_rows": Vector2(43, 53), "ink": "light", "text_inside": true},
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
	"type_tag": {"region": Rect2(2, 42, 76, 12), "ink_rows": Vector2(43, 53), "ink": "light", "text_inside": true},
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
	"text_box": {"region": Rect2(48, 210, 234, 178), "ink_columns": Vector2(50, 280), "ink": "dark",
			"first_paragraph_gap_rows": 3, "source_mirror": true, "frame_components": true,
			"source_full_width": true, "rule_lines": true},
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
			"frame_connect_faint": true, "frame_connect_faint_bottom": 250,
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
			"type_tag": {"region": Rect2(10, 57, 105, 12), "ink_rows": Vector2(58, 68), "ink": "light", "text_inside": true},
			#panel u 9-219, v 75-260 (the grey art starts at u 219)
			"text_box": {"region": Rect2(17, 80, 190, 180), "ink_columns": Vector2(19, 205), "ink": "dark", "paragraph_gap_rows": 11},
			"ability_style": {"size": 14.0, "min_size": 10.0, "line_height": 1.15, "left": 21, "right": 204, "color": Color("1e1d1b"), "paragraph_gap": 0.35},
			"flavor_style": {"size": 11.0, "min_size": 8.5, "line_height": 1.2, "left": 21, "right": 204, "color": Color("3c3a38"), "gap": 6},
		},
	},
	"rotated": true,
	"keep_english": ["name"],
	"flavor_first": true,
	#dark tag under the title (MAIN SCHEME): small grey-white text at v 59-67
	#(u 51-106 on 1B; elsewhere on other stages: text_inside then refuses a
	#text cut by the region, and the tag stays in English)
	"type_tag": {"region": Rect2(44, 57, 86, 12), "ink_rows": Vector2(58, 68), "ink": "light", "text_inside": true},
	#white panel right of the art: u 17-187, v 80-200 (the threat box starts
	#at v 200, the set number at v 215)
	"text_box": {"region": Rect2(17, 80, 170, 120), "ink_columns": Vector2(19, 185), "ink": "dark", "paragraph_gap_rows": 12},
	"type_style": TYPE_STYLE,
	"traits_style": TRAITS_STYLE,
	"ability_style": {"size": 14.0, "min_size": 10.0, "line_height": 1.15, "left": 21, "right": 184, "color": Color("1e1d1b"), "paragraph_gap": 0.35},
	"flavor_style": {"size": 11.0, "min_size": 8.5, "line_height": 1.2, "left": 21, "right": 184, "color": Color("3c3a38"), "gap": 6},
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
			"dark_band": {"margin_rows": [Vector2(53, 56), Vector2(67, 68)]}},
	#lines of a paragraph are at most 8 rows apart, paragraphs 12+
	#the panel's left frame line (u 204-205) shows near its bottom: the rows
	#repeated over the text must be clean over the whole width
	"text_box": {"region": Rect2(202, 80, 202, 182), "ink_columns": Vector2(206, 400), "ink": "dark",
			"paragraph_gap_rows": 10, "graphic_min_rows": 20, "source_full_width": true,
			#the frame is slanted (u ~199 at the top, ~191 at the bottom): the
			#reminder under the picture starts at u 199-201
			"below_graphic_left": 196,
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
				"frame_components": true, "frame_scan_top": 356, "keep_out": [Rect2(254, 362, 36, 14)]},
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
		"type_tag": {"region": Rect2(2, 49, 64, 13), "ink": "light"},
		#ink from x 48 and down to y 371: below, the box's rounded corners
		#(text ends at y 371 on Web-Shooter). A long text goes down to y ~379
		#(Energy Daggers): the region goes down to y 385 (the footer band
		#starts at y 388), the box's rounded bottom and the hero icon there
		#are frame (frame_components, looked for from y 356 only: never
		#covered, never taken for text). keep_out: the hero icon over the
		#box's bottom right corner (x 256+, from y 370 on every upgrade
		#measured; no text there)
		"text_box": {"region": Rect2(38, 254, 240, 132), "ink_columns": Vector2(48, 274), "ink": "dark",
				"frame_components": true, "frame_scan_top": 356, "keep_out": [Rect2(254, 369, 24, 18)]},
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
const CARD_OVERRIDES := {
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
static func template_variant(card_data: Dictionary) -> String:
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
	if !TEMPLATES.has(type_code):
		return {}
	var template = TEMPLATES[type_code].duplicate(true)
	var variants = template.get("variants", {})
	template.erase("variants")
	for key in variants.get(variant, {}):
		template[key] = variants[variant][key]
	for key in CARD_OVERRIDES.get(card_id, {}):
		template[key] = CARD_OVERRIDES[card_id][key]
	return template

#measures the English text on the card image: one entry per part (title,
#type_tag, traits, text_box; title and traits only when the template has
#them). A part that can't be measured safely holds
#{"error": reason} instead: the overlay then keeps the English for it.
#An image that doesn't fit at all gives {"error": reason}.
#Results are cached per card and texture size (Engine metadata: GDScript 3
#has no static variables)
static func analyze(card_id: String, texture: Texture, template: Dictionary, has_subname := false) -> Dictionary:
	if !texture or !template:
		return {"error": "no texture or template"}
	var size = texture.get_size()
	if abs(size.x / size.y - CARD_UNITS.x / CARD_UNITS.y) > MAX_ASPECT_DIFFERENCE:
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
	var k = size / CARD_UNITS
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
	var region: Rect2 = spec["region"]
	var rows = spec.get("ink_rows", Vector2(region.position.y, region.end.y - 1))
	#dark_band: the text is printed on a dark band whose left end changes
	#from card to card (art, frame): region is only the search area, the
	#band is found in it and the text is measured inside the band only
	var dark_band = spec.get("dark_band", {})
	if dark_band:
		var band = _find_dark_band(image, k, region, dark_band["margin_rows"])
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
	var first = ink_columns.find(true)
	var last = ink_columns.find_last(true)
	if first < 0:
		return {"error": "no text found"}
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
static func _find_dark_band(image: Image, k: Vector2, region: Rect2, margin_rows: Array) -> Array:
	var last = int(region.end.x) - 1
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
static func _non_background_columns(image: Image, k: Vector2, region: Rect2, rows: Vector2, ink_columns: Array) -> Array:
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
	var result = []
	for i in ink_columns.size():
		result.append(ink_columns[i] or means[i] < best - 0.03)
	return result

#a vertical band (upgrade names, printed reading upwards): same as
#_analyze_band along the y axis
static func _analyze_vertical_band(image: Image, k: Vector2, spec: Dictionary) -> Dictionary:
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
		#frame_scan_bottom: last row of that scan, in the frame's bottom band
		#(the band is then its bottom border: a letter just above it is not)
		var scan_bottom = spec.get("frame_scan_bottom", region.end.y - 1)
		#frame_scan_top: first row of that scan (default: the region's top),
		#for frames whose border only reaches into the bottom of the region
		#(the art and the traits line above are never taken for frame)
		var scan_top = spec.get("frame_scan_top", region.position.y)
		#a rule line reaching the scanned area's border is not frame
		frame = _border_components(image, k, Rect2(scan_left, scan_top, cols.y - scan_left + 1, scan_bottom - scan_top + 1), spec["ink"], keep_out + _grown(rules, 1), spec.get("frame_connect_faint", false), spec.get("frame_connect_faint_bottom", 100000))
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
	if !clusters and !graphics:
		return {"error": "no text found"}
	var result_clusters = []
	#UI 4-3-4b: each cluster's extent with its faint ends (a small period,
	#anti-aliased letter ends lighter than ink): what the covers must hide
	var cover_clusters = []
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
				return {"error": "text touches the frame or the art at (u %d, v %d)" % [touching.x, touching.y]}
		result_clusters.append(rect)
		cover_clusters.append(_faint_extent(image, k, rect, first_col, cols.y, spec["ink"], keep_out, frame, int(spec.get("faint_reach", FAINT_REACH))))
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
	#UI 4-3-4b: rows with faint marks (lighter than ink: JPEG ringing of the
	#letters, pieces of icons or frame) are avoided when possible: repeated
	#over the text they showed as dotted lines (01005) or dark specks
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
	#UI 4-3-5a, one card only (CARD_OVERRIDES): source_rows (card rows) of
	#the background repeated over the text, measured on that card (01046:
	#the rows found between its paragraphs held the faint descenders of the
	#line above, repeated as two dotted vertical lines)
	if spec.has("source_rows"):
		best = spec["source_rows"] - Vector2(y0, y0)
	if !result_clusters and !graphics:
		return {"error": "no text found"}
	if best.y - best.x < 4:
		return {"error": "no text-free rows to hide the text with"}
	var row_levels = _row_levels(image, k, region, cols, spec["ink"], keep_out)
	#UI 4-3-5b: the paper of each row, and the covers widened to all the
	#text of their rows (see _paper_spans)
	var paper_spans = []
	if spec["ink"] == "dark" and !spec.get("no_paper_spans", false):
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
	return {
		"clusters": result_clusters,
		"cover_clusters": cover_clusters,
		"graphics": graphics,
		"source_rows": Vector2(y0 + best.x, y0 + best.y),
		"left": region.position.x,
		"width": region.size.x,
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
	for y in range(int(region.position.y), int(region.end.y)):
		var count = 0
		var first = -1
		var last = -1
		for x in range(int(cols.x), int(cols.y) + 1):
			if _is_ink(image, k, x, y, spec["ink"], keep_out):
				count += 1
				if first < 0:
					first = x
				last = x
		full.append(count >= width * RULE_MIN_FILL)
		extents.append(Vector2(first, last))
	var result = []
	for r in _runs(full):
		if !r[2] or r[1] - r[0] + 1 > RULE_MAX_ROWS:
			continue
		var first = 9999
		var last = -1
		for i in range(r[0], r[1] + 1):
			first = min(first, extents[i].x)
			last = max(last, extents[i].y)
		result.append(Rect2(first, region.position.y + r[0], last - first + 1, r[1] - r[0] + 1))
	return result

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
static func _border_components(image: Image, k: Vector2, area: Rect2, ink: String, keep_out: Array, connect_faint := false, connect_faint_bottom := 100000) -> Dictionary:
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
