extends RefCounted
## The names and reasons of the simulation in words a player can use. Display only:
## what is stored, compared or sent back to the simulation keeps its own spelling.
static var _ledge: RegEx
static var _cut: RegEx
static var _form: RegEx

## What the player's tests have shown each rock to be: {"awakening-lot-02": "Nickel ore"}.
## The terminal fills this in from material_identity.gd each time it reads the records.
static var known := {}

## What was made from a sample, by the front of its stored name.
const FORMS := {"refined":"Refined part of", "residue":"Waste rock from", "cast":"Cast blank of", "fragments":"Fragments of", "tray":"Tray of",
	"electrical":"Electrical part of", "solar":"Solar collector of", "sieve-fine":"Fine grains of", "sieve-coarse":"Coarse grains of",
	"coupon-fine":"Pressed fine grains of", "coupon-coarse":"Pressed coarse grains of"}

## Why a test cannot run yet, as the simulation says it, and what a player reads.
## Anything that is not here is shown as it came: a missing word is never guessed.
const REASONS := [
	["seat the processed lot", "The refined material has to sit in the test fixture first."],
	["seat the cast blank", "The cast blank has to sit in the test fixture first."],
	["seat conductor in", "The finished part has to sit in the test fixture first, with nothing pressing on it."],
	["seat precursor in", "The part has to sit in the test fixture first, with nothing pressing on it."],
	["seat ", "The sample has to sit in the test fixture first."],
	["release fixture and finish transport", "Something else is in the test fixture, or the arm is still carrying. That comes first."],
	["release ", "Something else is still in the test fixture. Take it out first."],
	["deployed port tool required", "The arm has to be unfolded, with its tool fitted."],
	["working port tool and secured sample", "The arm needs its tool, and the sample has to sit in the test fixture."],
	["powered computation and thermal", "The computer and the heater have to be switched on."],
	["powered cpu and opti", "The computer and the eye have to be switched on."],
	["powered optics and sample visibility", "The sample has to be in front of the eye, and the eye switched on."],
	["powered optics required", "The eye has to be switched on."],
]

static func reason(native: String) -> String:
	for lead in ["Blocked: ", "BLOCKED: "]:
		if native.begins_with(lead):
			return lead + reason(native.trim_prefix(lead))
	var low := native.to_lower()
	for pair in REASONS:
		if low.begins_with(pair[0]):
			return pair[1]
	return tidy(native)

## "awakening-lot-02-fresh-04" is the fourth piece of the second specimen. Once the
## player knows the material, that comes first: "Nickel ore (specimen 2), piece 4".
static func lot(id: String) -> String:
	return tidy(id)

## True when all that is missing is a sample in the fixture or a tool on the arm.
static func only_setup(native: String) -> bool:
	return reason(native.get_slice("\n", 0).trim_prefix("Blocked: ")) in REASONS.map(func(pair): return pair[1])

## A note of several lines, line by line.
static func note(text: String) -> String:
	if only_setup(text):
		text = text.trim_prefix("Blocked: ")
	return "\n".join(Array(text.split("\n")).map(func(line): return reason(line)))

## A sentence or a list entry with every such id in it spelled out.
static func tidy(text: String) -> String:
	text=text.replace("bot-bit:crash-bot-01","Mining bot drill bit").replace("bot-bit:crash-bot-02","Second mining bot drill bit")
	if not "awakening-lot-" in text and not "crash-" in text:
		return text
	if _ledge == null:
		_ledge = RegEx.create_from_string("awakening-lot-(\\d+)(?:-fresh-(\\d+))?")
		_cut = RegEx.create_from_string("crash-(outcrop|crag)-([a-z])[:-](cut|portion)-(\\d+)")
		_form = RegEx.create_from_string("campaign-([a-z-]+):(?=awakening-lot-|crash-)")
	for hit in _form.search_all(text):
		if FORMS.has(hit.get_string(1)):
			text = _swap(text, hit.get_string(), FORMS[hit.get_string(1)] + " ")
	for hit in _ledge.search_all(text):
		var piece := hit.get_string(2)
		text = _swap(text, hit.get_string(), "%s%s" % [_called("awakening-lot-" + hit.get_string(1), "Specimen %d" % int(hit.get_string(1))), "" if piece.is_empty() else ", piece %d" % int(piece)])
	for hit in _cut.search_all(text):
		text = _swap(text, hit.get_string(), "%s, %s %d" % [_called("crash-%s-%s" % [hit.get_string(1), hit.get_string(2)], "%s %s" % [hit.get_string(1).capitalize(), hit.get_string(2).to_upper()]), "sample" if hit.get_string(3) == "cut" else "portion", int(hit.get_string(4))])
	return text.replace("campaign-cell:", "Cell of ")

static func _called(rock: String, place: String) -> String:
	return "%s (%s)" % [known[rock], place.left(1).to_lower() + place.substr(1)] if known.has(rock) else place

## A place the player goes to, with what it is made of behind it: "Outcrop A (iron ore)".
static func place(rock: String, called: String) -> String:
	return "%s (%s)" % [called, String(known[rock]).to_lower()] if known.has(rock) else called

## The first one only, so "…-02" does not eat the start of "…-02-fresh-04".
static func _swap(text: String, old: String, new: String) -> String:
	var at := text.find(old)
	return text if at < 0 else text.left(at) + new + text.substr(at + old.length())

## A plan step as it is shown. The plan itself keeps the simulation's words.
static func row(text: String, native_note: String) -> String:
	return tidy(text.replace("[BLOCKED]", "[SET UP FIRST]") if only_setup(native_note) else text)
