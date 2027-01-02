extends RefCounted
## What each upgrade changed, in the words and pictures of the upgrade screen
## (docs/UPGRADE_REVEAL_MK1.md). was: how it stood before. now: what is better.
## go: what to do to feel it. show: how upgrade_compare.gd draws the difference:
## bar (a measured amount), race (the same job done by both), eye (the picture itself),
## read (what a rock tells), reach (how far), make (what comes out), work (somebody else does it), hop, lift.
## Times and factors are those of the native core (everward_sim_core.hpp, salvage.hpp).

const WORDS := {
	"drive":{"was":"The wreck lay where it fell.", "now":"You drive and turn wherever the ground lets you.", "go":"W and S drive, A and D turn.", "show":"reach", "label":"Where you can go"},
	"road-wheels":{"was":"Bare belts dragged over the stones.", "now":"You cross the basin in two thirds of the time.", "go":"Drive out over the open floor.", "show":"race", "unit":"m/s", "label":"Top speed"},
	"tray":{"was":"There was room for very little.", "now":"You carry more before you have to unload.", "go":"Take one more sample home.", "show":"bar", "label":"Room on board"},
	"metrology":{"was":"Every rock was only a rock.", "now":"You can tell heavy rock from light rock of the same size.", "go":"In Research, measure the density of a sample.", "show":"read", "label":"What a rock tells you"},
	"screen":{"was":"Crushed rock was one grey heap.", "now":"You sort it by grain, and use each size for what it suits.", "go":"In Research, sort a crushed sample.", "show":"read", "label":"What a crushed rock tells you"},
	"xrf":{"was":"You guessed what a rock was made of.", "now":"You read which elements are in it.", "go":"In Research, scan a sample with X-rays.", "show":"read", "label":"What a rock tells you"},
	"vibration":{"was":"You saw only the outside of a rock.", "now":"You hear cracks and hollows inside it.", "go":"In Research, tap a sample and listen.", "show":"read", "label":"What a rock tells you"},
	"thruster":{"was":"The ground had you.", "now":"You can jump over what you cannot drive round.", "go":"At the rift, press Space.", "show":"hop", "label":"At the edge of the rift"},
	"collector":{"was":"Less of the sun's light was put to use.", "now":"The battery fills faster in daylight.", "go":"Watch Solar in the power strip.", "show":"bar", "label":"Power from the sun"},
	"battery":{"was":"You had to rest sooner.", "now":"You work longer on one charge, and last longer in the dark.", "go":"Charge up to the new top.", "show":"bar", "label":"What the battery holds"},
	"lens":{"was":"The damaged first eye.", "now":"Edges, cracks and distant rocks come out of the blur.", "go":"Close the computer and look around.", "show":"eye", "label":"What you see"},
	"scan-mirror":{"was":"A sharp lens in front of too few pixels.", "now":"Three times the detail across the picture.", "go":"Stand still and look far away.", "show":"eye", "label":"What you see"},
	"fine-scan":{"was":"The mirror moved in coarse steps.", "now":"The sharpest picture this eye can give.", "go":"Stand still and look far away.", "show":"eye", "label":"What you see"},
	"filter-red":{"was":"One colour fewer.", "now":"Red comes back into the world.", "go":"Hold still, and the colour builds up.", "show":"eye", "label":"What you see"},
	"filter-green":{"was":"One colour fewer.", "now":"Green comes back into the world.", "go":"Hold still, and the colour builds up.", "show":"eye", "label":"What you see"},
	"filter-blue":{"was":"One colour fewer.", "now":"Blue comes back into the world.", "go":"Hold still, and the colour builds up.", "show":"eye", "label":"What you see"},
	"full-colour":{"was":"A grey world.", "now":"Red, green and blue, all at once.", "go":"Close the computer and look around.", "show":"eye", "label":"What you see"},
	"bit":{"was":"The arm could only cut 0.1 kg at a time.", "now":"Each drill pass brings in 0.5 kg.", "go":"In Recovery, drill the rock beside you.", "show":"bar", "from":0.1, "to":0.5, "unit":"kg", "label":"Rock from one pass"},
	"hard-bit":{"was":"A pass took 60 s and 1500 J.", "now":"A pass takes 36 s and 900 J.", "go":"Drill again, and watch the clock.", "show":"race", "from":60.0, "to":36.0, "unit":"s", "label":"One drill pass"},
	"starboard-arm":{"was":"Nothing braced the wreck, so one arm had to press gently.", "now":"Every arm job takes a third less time.", "go":"Start any arm job and watch both arms.", "show":"race", "from":60.0, "to":40.0, "unit":"s", "label":"A one-minute arm job"},
	"insulated-lead":{"was":"The bots charged slowly.", "now":"They charge at twice the power.", "go":"Send a bot out more often.", "show":"race", "from":60.0, "to":30.0, "unit":"s", "label":"The same charge for a bot"},
	"wide-tray":{"was":"Each trip brought 1 kg.", "now":"Each trip brings 1.5 kg.", "go":"Keep a mining bot at work.", "show":"bar", "from":1.0, "to":1.5, "unit":"kg", "label":"Rock from one trip"},
	"track-rollers":{"was":"The bots crept, and kept to the rock beside them.", "now":"They reach every rock on this side of the rift.", "go":"In Workers, send a bot to a far rock.", "show":"race", "from":3.0, "to":1.0, "unit":"", "label":"The same trip"},
	"cache":{"was":"Rock had no place but the probe.", "now":"You can store what the big buildings need.", "go":"Drill rock and bring it in.", "show":"bar", "label":"Room for rock"},
	"cache-wall":{"was":"A working bot filled it up.", "now":"The bots can go on for longer.", "go":"Leave a bot digging.", "show":"bar", "label":"Room for rock"},
	"strong-press":{"was":"Some rock stood all the force there was.", "now":"No rock found here so far withstands it.", "go":"In Research, press a rock that held.", "show":"bar", "from":750.0, "to":1500.0, "unit":"N", "label":"Force of the press"},
	"reaction-cell":{"was":"Heat told you nothing about gas.", "now":"You weigh what a hot rock takes from a gas.", "go":"In Research, heat a sample in rock gas.", "show":"read", "label":"What a rock tells you"},
	"sample-changer":{"was":"You loaded and tested every sample yourself.", "now":"New samples go through your list of tests alone.", "go":"Give it its list in Workers.", "show":"work", "label":"Who runs the tests"},
	"recycler":{"was":"Failed parts only took up room.", "now":"Nine tenths of their weight is building rock again.", "go":"Give it scrap in Workers.", "show":"bar", "from":0.0, "to":90.0, "unit":"%", "label":"Of your waste, used again"},
	"station":{"was":"Tests waited for a place to run.", "now":"You have a bench beside the rocks.", "go":"Bring it a sample.", "show":"read", "label":"What a rock tells you"},
	"fabricator":{"was":"You could only use what you found.", "now":"You turn hard rock into parts.", "go":"Open Recovery, and choose what to make.", "show":"make", "label":"What you can make"},
	"bot":{"was":"Every stone was dug by you.", "now":"It digs, drives home and unloads, again and again.", "go":"Send it to a rock, and do something else.", "show":"work", "label":"Who does the digging"},
	"scout":{"was":"You had to look at every rock yourself.", "now":"It goes out, looks, and brings back a report.", "go":"Send it out from Workers.", "show":"reach", "label":"What you know of the basin"},
	"furnace":{"was":"Metal and ice were only rock.", "now":"Sunlight melts metal and bakes out gas.", "go":"Drive up to it and press F.", "show":"make", "label":"What you can make"},
	"tender":{"was":"The fire waited for you.", "now":"It feeds the furnace on its own, by day.", "go":"Drive off, and let it work.", "show":"work", "label":"Who feeds the furnace"},
	"gas-bottle":{"was":"The gas store was full at 4 kg.", "now":"The furnace has room for 10 kg of gas.", "go":"Let the furnace fill it.", "show":"bar", "from":4.0, "to":10.0, "unit":"kg", "label":"Gas in store"},
	"fan-array":{"was":"One torn strip of the old fan.", "now":"In full light it gives as much as three collectors.", "go":"Face the sun and watch Solar.", "show":"bar", "label":"Power from the fan"},
	"flyer":{"was":"What lay behind a rise stayed hidden.", "now":"You can look at the basin from above.", "go":"Press Q to fly it yourself.", "show":"reach", "label":"What you can see of the basin"},
	"tender-sled":{"was":"The tender carried 3 kg at a time.", "now":"It fills the whole furnace in one trip.", "go":"Watch it come home.", "show":"bar", "from":3.0, "to":9.0, "unit":"kg", "label":"Ice from one trip"},
	"mirror-row-1":{"was":"One small dish of sunlight.", "now":"More light falls on the furnace.", "go":"The next cast is quicker.", "show":"bar", "from":0.0, "to":4.0, "unit":"m²", "label":"Mirrors on the furnace"},
	"mirror-row-2":{"was":"Four square metres.", "now":"Three times the mirrors.", "go":"The next cast is quicker.", "show":"bar", "from":4.0, "to":8.0, "unit":"m²", "added":true, "label":"Mirrors on the furnace"},
	"mirror-row-3":{"was":"A small field.", "now":"More than twice the mirrors.", "go":"The next cast is quicker.", "show":"bar", "from":12.0, "to":16.0, "unit":"m²", "added":true, "label":"Mirrors on the furnace"},
	"mirror-row-4":{"was":"A field.", "now":"More than twice the mirrors.", "go":"The next cast is quicker.", "show":"bar", "from":28.0, "to":32.0, "unit":"m²", "added":true, "label":"Mirrors on the furnace"},
	"mirror-row-5":{"was":"One row short.", "now":"The field is whole.", "go":"Bake the gas for the launch.", "show":"bar", "from":60.0, "to":36.0, "unit":"m²", "added":true, "label":"Mirrors on the furnace"},
	"launch-tank":{"was":"There was nowhere to keep a launch's worth of gas.", "now":"One tank holds all the gas a launch takes.", "go":"Fill it.", "show":"bar", "from":10.0, "to":400.0, "unit":"kg", "label":"Gas in store"},
	"launch-nozzle":{"was":"One nozzle could not lift you and your gas.", "now":"Two nozzles lift you and all of your gas.", "go":"Fill the tank. Then leave.", "show":"lift", "label":"Full of gas, engines on"},
	"weld":{"was":"Two halves, held by latches.", "now":"Both halves of you are one ship.", "go":"Fly to the rock.", "show":"reach", "label":"Where you can go"},
	"builder":{"was":"You had no hands out here.", "now":"It builds in the dark while you watch.", "go":"Order the dock.", "show":"make", "label":"What you can make"},
	"dock":{"was":"Nothing could be built in orbit.", "now":"Machines and ships can be made here.", "go":"Order the first machine.", "show":"make", "label":"What you can make"},
	"digger":{"was":"The iron stayed in the rock.", "now":"It brings up ice and iron without rest.", "go":"Watch it from the low eye.", "show":"work", "label":"Who does the digging"},
	"probe":{"was":"You knew one rock.", "now":"One more far place can be looked at.", "go":"Send it off.", "show":"reach", "label":"What you know"},
	"freighter":{"was":"What was far away stayed there.", "now":"It fetches what this rock does not have.", "go":"Give it a road.", "show":"work", "label":"Who does the hauling"},
	"silo":{"was":"The store was full.", "now":"The dock keeps more in store.", "go":"Let the diggers fill it.", "show":"make", "label":"What you can keep"},
	"engine":{"was":"Its throat had burned away.", "now":"Your own engine can burn again.", "go":"Try it.", "show":"reach", "label":"Where you can go"},
	"factory":{"was":"You ordered every machine by hand.", "now":"It keeps a whole fleet built.", "go":"Give it its list in Workers.", "show":"work", "label":"Who builds the fleet"},
	"yard-bot":{"was":"The dock had no hands this strong.", "now":"It builds a ship around its own two arms.", "go":"Order the spine.", "show":"make", "label":"What you can make"},
	"yard-spine":{"was":"There was only an empty gantry.", "now":"The keel hangs there, ready for its parts.", "go":"Order what comes next.", "show":"make", "label":"What you can make"},
	"yard-hold":{"was":"The dock's stores ran over.", "now":"600 kg more iron and 400 kg more gas fit in.", "go":"Let the diggers fill it.", "show":"make", "label":"What you can keep"},
	"yard-port":{"was":"Small diggers scratched the ground.", "now":"A great drill brings up rock without rest.", "go":"Watch it in the yard.", "show":"work", "label":"Who does the digging"},
	"yard-starboard":{"was":"One great arm did the digging.", "now":"Two of them work side by side.", "go":"Watch them in the yard.", "show":"work", "label":"Who does the digging"},
	"yard-cooler":{"was":"Nothing that runs hot could be fitted.", "now":"The heat has a way out.", "go":"Order the refinery or the engine.", "show":"make", "label":"What you can make"},
	"yard-refinery":{"was":"Most of the rock was thrown away.", "now":"More of it ends up as iron.", "go":"See the iron come in.", "show":"work", "label":"Who makes the iron"},
	"yard-bridge":{"was":"The ship had no eyes.", "now":"You can look out of its cabin.", "go":"Press X in the yard.", "show":"reach", "label":"What you can see"},
	"yard-engine":{"was":"Parts under a gantry.", "now":"A whole ship, far larger than you.", "go":"Watch its first burn.", "show":"reach", "label":"What you have made"},
	"old-wrecks":{"was":"As far as you knew, you were the first out here.", "now":"Somebody built ships long before you.", "go":"Look at the rest of it. O opens your notes.", "show":"reach", "label":"What you know"},
	"old-record":{"was":"It knocked or blinked, and waited.", "now":"It has told you its side.", "go":"Read it with O.", "show":"reach", "label":"What you know"},
	"old-whole":{"was":"Two wrecks and seven riddles.", "now":"You know what neither record says.", "go":"Read the end of your notes with O.", "show":"reach", "label":"What you know"},
	"lost-house":{"was":"You only knew their ships.", "now":"You know where some of them lived.", "go":"Listen at each of its three ends. One may still be alive.", "show":"reach", "label":"What you know"},
	"woken-house":{"was":"A dead house, and a number left out.", "now":"It is awake, and its light stays on.", "go":"Look round inside. Something in there is not like the rest.", "show":"reach", "label":"What you know"},
	"star-house":{"was":"Two old peoples, and nobody else.", "now":"Under this sun lived somebody else again.", "go":"Look at what stands round the house.", "show":"reach", "label":"What you know"},
	"star-people":{"was":"A closed bud and an empty house.", "now":"It is open, and a light points to another star.", "go":"Read your notes with N. There is a new star on your map.", "show":"reach", "label":"What you know"},
	"read-right":{"was":"Three ways to greet it, and only one was theirs.", "now":"You read them from their world.", "go":"Now count.", "show":"reach", "label":"What you know"},
	"float-ring":{"was":"The bell held the jet, and metal can only get so hot.", "now":"A field holds it. Every kilogram of gas takes you further.", "go":"Burn hard, and watch how hot the ring gets.", "show":"bar", "from":100.0, "to":130.0, "unit":"%", "label":"Push, and speed from the same gas"},
	"yard-own":{"was":"It was lines on a drawing board.", "now":"Every part of it is where you put it.", "go":"Look at it in the yard: X. Then F, and you fly it.", "show":"reach", "label":"What you have made"},
	"refit":{"was":"It flew with the parts it was first given.", "now":"It went back into the berth, and came out as its next version.", "go":"Take it round the hoops again. In the yard you can see what it was before.", "show":"reach", "label":"What you have made"},
	"makes":{"was":"Your yard knew one way to build each part.", "now":"It has learned a better one: lighter and stronger.", "go":"On the drawing board, press Newest makes. A ship that flies already can come back for them.", "show":"reach", "label":"What the yard knows"},
	"swarm":{"was":"You had one pair of eyes, wherever you went.", "now":"A whole swarm goes along, and looks for you.", "go":"Fly to a new world, and let them go with F.", "show":"reach", "label":"What you can see"},
	"swarm-map":{"was":"A ball of light with three places on it.", "now":"You have a map of it, and know what waits where.", "go":"Choose where to land: 1, 2 or 3.", "show":"reach", "label":"What you know"},
	"center":{"was":"You had to be there to work there.", "now":"You steer the crash site's workers from up here.", "go":"Open it with K, and choose its first program.", "show":"reach", "label":"What you can reach"},
	"module-foundry":{"was":"Heavy metal had to be fetched from far away.", "now":"Your diggers' own rock gives some too.", "go":"Keep the diggers at work.", "show":"make", "label":"Where heavy metal comes from"},
	"module-laboratory":{"was":"The center thought alone.", "now":"Each laboratory makes its programs come faster.", "go":"Give the center a program with K.", "show":"make", "label":"Who works things out"},
	"module-hangar":{"was":"Every berth beside the dock was spoken for.", "now":"Two more freighters can live here.", "go":"Make a freighter for it.", "show":"work", "label":"Who does the hauling"},
	"module-observatory":{"was":"The ship's own eye searched the sky.", "now":"A great mirror shows you where to look.", "go":"Search the sky with K.", "show":"reach", "label":"What you can see"},
	"module-receiver":{"was":"All that light went past you.", "now":"Mirrors catch it, and the station uses it.", "go":"Have it make mirrors, with K.", "show":"make", "label":"Where the power comes from"},
	"starlight":{"was":"All that light went out into the dark.", "now":"More of it is yours, and all your work goes faster.", "go":"Look at your star, from the sun station's card.", "show":"make", "label":"Where the power comes from"},
	"star-beam":{"was":"Past the last world, the light was too thin to push a sail.", "now":"A lens holds it together, and the sail keeps gaining.", "go":"J: see how far the other stars are now.", "show":"reach", "label":"How far you can go"},
	"great-heart":{"was":"Your dock was the largest place where you could build.", "now":"You build where the metal and the light are.", "go":"Say what its twelve sections are to be.", "show":"make", "label":"What you can build"},
	"great-ship":{"was":"Your ships fitted into a berth.", "now":"Your dock would fit into one of its halls.", "go":"Look for it in the sky over your dock.", "show":"make", "label":"What you have made"},
	"great-voyage":{"was":"The probe went alone, as far as its tank allowed.", "now":"Your great ship takes you, and the ships in its halls come along.", "go":"Look down from its hull, and send a lander to each place.", "show":"reach", "label":"Where you can go"},
	"ear":{"was":"News came in drop by drop.", "now":"Whole letters come in many times faster.", "go":"Wait for a letter.", "show":"race", "from":1000.0, "to":1.0, "unit":"", "label":"The same letter"},
	"child":{"was":"There was one of you.", "now":"There is someone new.", "go":"Wake it.", "show":"make", "label":"What you have made"},
	"mill":{"was":"Cold air, too thin to keep any warmth.", "now":"Iron dust in it holds the warmth back.", "go":"Build six of them, and the ground begins to help.", "show":"make", "label":"What you have made"},
	"thaw":{"was":"Ice under red sand, for longer than anybody knows.", "now":"Water in the ground, clouds, and a blue sky.", "go":"Ask the ground whether anything lives there, then sow.", "show":"make", "label":"What you have made"},
	"first-lake":{"was":"Low ground, with nothing in it but sand.", "now":"A lake with a shore, and a diver that can go into it.", "go":"Press X at the shore, and find out whether anything lives in the water.", "show":"make", "label":"What you have made"},
	"green-ground":{"was":"Bare stone, and rain running off it.", "now":"Life holds on there, and makes soil.", "go":"Sow moss and grass on it.", "show":"make", "label":"What you have made"},
	"forest":{"was":"Nothing on that world was taller than a stone.", "now":"A forest stands there, and goes on without you.", "go":"Come back later and see how far it got.", "show":"make", "label":"What you have made"},
	"green-water":{"was":"Clear water, with nothing in it.", "now":"It is full of life too small to see.", "go":"Plant kelp and reef, and something can hide there.", "show":"make", "label":"What you have made"},
	"living-sea":{"was":"A sea without a sound in it.", "now":"Schools of swimmers, and the sea feeds them by itself.", "go":"Press X and swim among them.", "show":"make", "label":"What you have made"},
	"star-sail":{"was":"Every star but one was only a light.", "now":"Six petals of iron film, and light pushes you to another sun.", "go":"Press J, open the other stars, and choose one.", "show":"reach", "label":"Where you can go"},
	"first-star":{"was":"One sun, and the worlds round it.", "now":"You are beside another sun, and have worlds of its own to find.", "go":"Press J and see what goes round it.", "show":"reach", "label":"Where you can go"},
	"body":{"was":"The wreck you woke in.", "now":"A whole ship, without a scar.", "go":"Look round.", "show":"reach", "label":"Where you can go"}}
const PLAIN := {"was":"", "now":"", "go":"", "show":"", "label":""}
## More of what came in the moment before: a card is enough, the big screen would only be in the way.
const SMALL := ["silo", "digger", "freighter", "probe", "mirrors", "star-yard", "great-section", "great-visit", "great-hall", "program-dig", "program-build", "program-freight", "program-stores", "program-study", "found-world", "new-ground", "lost-house", "star-house", "read-right"]

static func of(id: String) -> Dictionary:
	return PLAIN.merged(WORDS.get(id, {}), true)

## The number at the front of a text such as "12.5 kg", and what follows it.
static func split(text: String) -> Array:
	var n := text.strip_edges().get_slice(" ", 0)
	return [n.to_float(), text.strip_edges().trim_prefix(n).strip_edges()] if n.is_valid_float() else []

## from, to, unit for a drawn comparison. Empty when no two numbers are known.
static func numbers(win: Dictionary) -> Dictionary:
	var facts := of(String(win["id"]))
	if facts.has("to"):
		var from: float = facts["from"]
		return {"from":from, "to":float(facts["to"]) + (from if facts.get("added", false) else 0.0), "unit":facts["unit"]}
	var now := split(String(win.get("value", "")))
	if now.is_empty():
		return {}
	var was := split(String(win.get("was", "")))
	return {"from":was[0] if not was.is_empty() else 0.0, "to":now[0], "unit":now[1]}

static func amount(n: float, unit: String) -> String:
	var digits := 0 if absf(n - roundf(n)) < 0.005 else 1 if absf(n) >= 10.0 or absf(n*10.0 - roundf(n*10.0)) < 0.05 else 2
	return ("%.*f %s" % [digits, n, unit]).strip_edges()
