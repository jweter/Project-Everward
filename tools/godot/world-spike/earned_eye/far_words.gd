extends RefCounted
## What the family says (docs/FAR_FAMILY_MK1.md). Native says what happened and to whom; this puts
## it into the mouth of whoever writes: by what it does better, what it was told, and where it is.

## Whoever is first at a place names it, each in its own way.
const NAMES := {
	"shepherd":{"engine":"Gatepost", "eye":"Comb", "hold":"Sheepdog"},
	"hollow":{"engine":"Stepstone", "eye":"Echo", "hold":"Cellar"},
	"plume":{"engine":"Geyser", "eye":"Lace", "hold":"Kettle"},
	"fire":{"engine":"Furnace", "eye":"Ember", "hold":"Forge"},
	"last":{"engine":"Farthest", "eye":"Lookout", "hold":"Doorstep"}}
## What it is, for the list and for the line under a picture.
const WHAT := {
	"shepherd":"a small moon beside a ring of ice", "hollow":"a grooved moon, too light for its size",
	"plume":"a white moon with jets at one pole", "fire":"a moon of lava and frost", "last":"the outermost moon, dark and cold"}
const BETTER := {"engine":"goes far", "eye":"sees well", "hold":"carries much"}
const TASK := {"look":"told to look", "dock":"told to build a dock", "spread":"told to make others"}

const ARRIVED := {
	"shepherd":"There is a ring here. Ice, most of it no larger than you, thousands of kilometres of it laid out as thin as paint. This moon goes round just outside, and pulls every straggler back into line. It has a ridge round its middle where the ring has snowed on it.",
	"hollow":"Grooves run all the way round this one, side by side, as if something had combed it. I weighed it by how it bent my path. It is far too light. A third of it must be nothing at all.",
	"plume":"I saw it from half the way off: a white moon with a fan of light standing on its south pole. It is ice, blown out through cracks, straight up, as high as the moon is wide. It falls back as snow, and that is why everything here is white.",
	"fire":"It glows. There are lakes of melted rock down there with black skins that tear and close again. Its neighbours pull it out of shape on every round, and that keeps it hot. On the night side the breath of the vents falls as frost.",
	"last":"This is the last thing that goes round. It is as dark as soot, and so cold that my joints creak. From here I can see where our own light comes from, and it is small.\n\nThere is one more light. It is blue. It does not go round with us: it has a road of its own, round the sun, and it is much too fast for me to stop there. I have no gas for that, and nobody I know has. But you have the great engine. I thought you would want to know."}
const AGAIN := {
	"shepherd":"I am at %s. The ring is as it was told, only larger.", "hollow":"I am at %s. The grooves are really there.",
	"plume":"I am at %s. It snows.", "fire":"I am at %s. I keep to the night side.", "last":"I am at %s, and I have seen the blue light for myself."}
const DEEP := {
	"shepherd":"There is a gap in the ring, no wider than your basin. The moon keeps it swept. It is a short cut: whoever goes through it instead of round saves a quarter of every way beyond.",
	"hollow":"I looked into the grooves. They are open at the bottom. There are caves under them with walls of clean iron, some as wide as your dock. Whoever digs there gets half as much iron again.",
	"plume":"The jets are warm at the root. I tasted the snow: there is salt in it. Salt means that the ice was water, and that the water lay on rock. There is a sea under this ice, and it has never seen a star.",
	"fire":"There is a vein where the lava has drained away, and it is the metal your engine throat is made of. Whoever digs there gets twice as much of it.",
	"last":"I have kept my eye on the blue light. It is not always the same blue. It changes a little as the months go by, and then it changes back. Ice does not do that. Neither does rock. I do not know what does."}
const HOW_CLOSER := {"eye":"My second eye sees warmth, and there is something the first one missed.\n\n%s", "":"You said to look closer, so I did.\n\n%s"}
const ASKS := "There are jets in front of me, and I have to decide something.\n\nI could fly through one. Then I would know what is under the ice. But the grains are as hard as sand, and they would take a bite out of my fans.\n\nOr I go round, and never know.\n\nWhat would you do? If I hear nothing, I will decide it myself."
const THROUGH := "I went through.\n\nIt was like flying through gravel. Some of my petals are full of holes now. It takes me twice as long to fill my tank, and I would do it again.\n\n%s"
const AROUND := {"engine":"I went round. I kept looking back at it.", "eye":"I went round.", "hold":"I went round. I have a lot in me that I would not like to lose. Somebody else can find out what is under there."}
const SETTLES := {
	"told":"You asked me to stay, and I have thought about it. The ground is good. I am unpacking.",
	"dock":"There is ice here and there is iron. You said to build a dock where I arrive, and this is where I arrive.",
	"spread":"There is ice here and there is iron, and that is all that anybody was ever made of. I am going to need a ring."}
const DOCK := {
	"hold":"It stands. I brought half of it along, so it did not take long.", "engine":"It stands. It is not as straight as yours, but I built it alone.",
	"eye":"It stands. I looked at yours for a long time before I left, and I have put right three things."}
const DOCK_THEN := {"spread":"Now I will make somebody.", "":"Whoever comes this way can fill two tanks here instead of one. And I will send you what I do not need."}
const PARCEL := "Something should have reached your dock just now. %s It is not much, but there will be more, for as long as I am here."
const MADE := {
	"engine":"I have made somebody. I gave it the engine I would have liked to have.", "eye":"I have made somebody. I gave it better eyes than mine, so that it can tell me what I am looking at.",
	"hold":"I have made somebody. It is mostly room."}
const MADE_THEN := {
	"look":"Its name is %s. It asked where I come from, and I told it about you. It has gone to look at what I have not seen.",
	"spread":"Its name is %s. I did not tell it what to do. It says that it will make others, so I suppose that this runs in the family."}
const RESTS := {
	"last":"There is nothing farther out that I could reach. I will stay here for a while and keep an eye on things.",
	"":"I can see one more moon from here, a long way out. I have done the sum three times. It takes %.0f metres a second to get there, and a full tank gives me %.0f.\n\nSomebody with a stronger engine could do it. Or anybody at all, if there were a dock here to fill a second tank."}

## What it answers when it is asked something. %s: its name.
const ANSWERS := {
	"closer":"%s: \"All right. Give me an hour and a half.\"", "known":"%s: \"I have looked at everything there is to look at.\"", "at_it":"%s: \"I am at it.\"",
	"under_way":"%s: \"I am between two places. Ask me when I am there.\"", "asking":"%s: \"I asked you first.\"", "busy":"%s: \"Later. I have my hands full.\"",
	"settle":"%s: \"I have seen what I came for. Yes, I will stay.\"", "settled":"%s: \"I live here already.\"", "no_ground":"%s: \"There is no iron here to build with.\"",
	"taken":"%s: \"There is a dock here already. One is enough.\"", "later":"%s: \"You told me to look, and I have not seen it all. Ask me when I can go no farther.\"",
	"through":"%s: \"I hoped you would say that.\"", "around":"%s: \"Then I will never know. All right.\"", "decided":"%s: \"I have decided that already.\""}

static func called(f: Dictionary, place: int) -> String:
	if place < 0:
		return "your dock"
	var p: Dictionary = f["places"][place]
	return NAMES[p["id"]][f["children"][int(p["seen_by"])]["better"]] if p["told"] else "a place nobody has told you about"

static func answer(who: String, word: String) -> String:
	return ANSWERS[word] % who if word in ANSWERS else ""

static func letter(f: Dictionary, l: Dictionary) -> String:
	var c: Dictionary = f["children"][int(l["who"])]
	var place: Dictionary = f["places"][int(l["place"])]
	var id := String(place["id"])
	match String(l["kind"]):
		"arrived":
			if int(place["seen_by"]) != int(l["who"]):
				return AGAIN[id] % called(f, int(l["place"]))
			return "%s\n\nI have called it %s." % [ARRIVED[id], called(f, int(l["place"]))]
		"closer":
			return HOW_CLOSER["eye" if c["better"] == "eye" else ""] % DEEP[id]
		"asks":
			return ASKS
		"through":
			return THROUGH % DEEP[id]
		"around":
			return AROUND[c["better"]]
		"settles":
			return SETTLES["told" if c["task"] == "look" else c["task"]]
		"dock":
			return DOCK[c["better"]] + "\n\n" + DOCK_THEN["spread" if c["task"] == "spread" else ""]
		"parcel":
			return PARCEL % ("There is heavy metal in it." if float(place["heavy"]) > 0.0 else "Ice, and iron.")
		"made":
			var other: Dictionary = f["children"][int(l["other"])]
			return MADE[other["better"]] + "\n\n" + MADE_THEN["look" if other["task"] == "look" else "spread"] % other["name"] + _plan(c, other)
		"rests":
			return RESTS["last"] if id == "last" else RESTS[""] % [float(f["last_step_mps"]), float(c["reach_mps"])]
	return ""

## What it was built to, when that was not its maker's own plan.
static func _plan(maker: Dictionary, other: Dictionary) -> String:
	return "" if other["version"] == maker["version"] or other["design"] == "" else "\n\nI changed the plan for it, so the plan needed a name. It is %s, version %d." % [other["design"], int(other["version"])]

static func subject(f: Dictionary, l: Dictionary) -> String:
	var at := called(f, int(l["place"]))
	return {"arrived":"At %s" % at, "closer":"More about %s" % at, "asks":"A question", "through":"Through the jets", "around":"Round the jets", "settles":"I am staying",
		"dock":"A dock at %s" % at, "parcel":"A parcel", "made":"Somebody new", "rests":"As far as I can go" if l["place"] < 4 else "Staying here"}[l["kind"]]

## What one of them is at, in a line.
static func doing(f: Dictionary, c: Dictionary) -> String:
	var at := called(f, int(c["at"]))
	var home := int(c["at"]) < 0
	match String(c["leg"]):
		"way":
			var place: Dictionary = f["places"][int(c["to"])]
			return "on the way%s to %s" % ["" if home else " from " + at, called(f, int(c["to"])) if place["told"] else "somewhere new"]
		"look":
			return "looking at %s" % at
		"fuel":
			return "digging ice for its tank at %s" % at
		"ask":
			return "waiting in front of the jets at %s" % at
		"build":
			return "building a dock at %s" % at
		"make":
			return "building somebody at %s" % at
		"send":
			return "has a dock at %s and sends parcels" % at
	return "resting at %s" % at
