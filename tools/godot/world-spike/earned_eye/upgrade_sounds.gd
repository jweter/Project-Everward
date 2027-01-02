extends RefCounted
## The ways a finished upgrade can sound, for the player to choose from (docs/ACHIEVEMENTS_MK1.md).
## Made by ../../audio/make_sounds.py. Every one of them lands at the same moments, because the
## part locks on and the banner drops with it: a new one has to do so too.
const SHORT_HITS := [1.41]
const GREAT_HITS := [1.47, 3.39, 4.83]
const DEFAULT := "cheer"
const MIX := "mix"
## id: the short forms take turns; great is for what changes the kind of machine you are.
const STYLES := {
	"cheer":   {"name":"Horns and cheer", "says":"Trumpets, cymbals and a crowd.", "short":["fanfare_1", "fanfare_2", "fanfare_3"], "great":"fanfare_grand"},
	"warm":    {"name":"Warm horns", "says":"Soft horns in a large hall. No cymbals, no crowd.", "short":["fanfare_warm_1", "fanfare_warm_2"], "great":"fanfare_warm_grand"},
	"strings": {"name":"Strings and voices", "says":"Strings and a choir that swell up.", "short":["fanfare_strings_1", "fanfare_strings_2"], "great":"fanfare_strings_grand"},
	"piano":   {"name":"Piano", "says":"A piano that climbs and opens out.", "short":["fanfare_piano_1", "fanfare_piano_2"], "great":"fanfare_piano_grand"},
	"harp":    {"name":"Harp and glass", "says":"A harp swept upwards, and glass bells.", "short":["fanfare_harp_1", "fanfare_harp_2"], "great":"fanfare_harp_grand"},
	"deep":    {"name":"Deep space", "says":"A low wave, and wide slow light.", "short":["fanfare_deep_1", "fanfare_deep_2"], "great":"fanfare_deep_grand"},
	"bell":    {"name":"One great bell", "says":"The quietest: a single bell, left to ring.", "short":["fanfare_bell_1", "fanfare_bell_2"], "great":"fanfare_bell_grand"},
	"mix":     {"name":"A different calm one each time", "says":"All of them in turn, except the horns with the cheer."},
}

static func valid(id: Variant) -> bool:
	return id is String and STYLES.has(id)

## turn counts the upgrades of this sitting.
static func pick(id: String, great: bool, turn: int) -> String:
	if id == MIX:
		var calm := STYLES.keys().filter(func(k): return k not in [DEFAULT, MIX])
		id = calm[turn % calm.size()]
		turn /= calm.size()
	var style: Dictionary = STYLES[id]
	return style["great"] if great else style["short"][turn % style["short"].size()]

static func hits(great: bool) -> Array:
	return GREAT_HITS if great else SHORT_HITS

static func fill(picker: OptionButton, before := "") -> void:
	for id in STYLES:
		picker.add_item(before + STYLES[id]["name"])
		picker.set_item_tooltip(picker.item_count - 1, STYLES[id]["says"])

static func index(id: String) -> int:
	return STYLES.keys().find(id)
