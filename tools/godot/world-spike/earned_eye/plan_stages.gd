extends RefCounted
## What Engineering shows of a plan: a few stages, each with where it is done and
## why (owner, Dec 26). The plan keeps every single test, because the card and
## the simulation work with those; here the ones that one press does are one line.
const Plan = preload("res://earned_eye/engineering_plan.gd")
const Plain = preload("res://earned_eye/plain_words.gd")
const Press = preload("res://earned_eye/one_press.gd")

const BENCH := "Research screen. The probe does it on its own bench, at the crash site."
const RECOVERY := "Recovery screen, at the crash site."
## key: [title, where, why]
const STAGES := {
	"eye":["Switch the eye on","Power screen, then this page.","Without a picture the probe cannot find rock or guide its arm."],
	"sample":["Get a rock sample","Recovery screen: pick a specimen near the probe, or cut one from the outcrop beside it.","Everything here is made from rock, so you need a piece to work with."],
	"look":["Test it without harming it",BENCH,"You learn what the rock is before you spend it. These tests leave it whole."],
	"part":["Melt it and make an electrical part",BENCH,"Refining keeps the useful material, and pressing gives it a shape you can build with. The check at the end proves that it works."],
	"glass":["Melt it and cast the glass",BENCH,"Clear glass lets light through. Only a test shows whether this rock gives clear glass."],
	"press":["Press it until it breaks or holds",BENCH,"You learn how strong this rock is. Rock that holds makes drill bits and machine parts."],
	"scanner":["Build and check the scanner",BENCH,"It shows which elements a rock contains. The check proves that it reads them right."],
	"lens":["Make and fit the lens",BENCH,"A sharper lens shows you rock that is farther away, in more detail."],
	"filter":["Cut and fit a colour filter",BENCH,"The eye sees only brightness. Each filter adds one colour."],
	"collector":["Make and fit the solar collector",BENCH,"More sunlight becomes power, so the battery fills faster."],
	"drive":["Build the drive and drive a first metre","Research screen for the drive, then the Power screen with both arms folded.","The part has to pull hard enough to move the wreck. With it the probe can drive to new rock."],
	"gas":["Learn what it takes to fly",BENCH,"Gravity tells you how much thrust you need. Gas from heated rock is what the thruster will burn off."],
	"thruster":["Make and fire a thruster",BENCH,"Firing it on the bench shows whether it can lift the wreck before you trust it."],
	"catch":["Catch a little gas","The card at the top names the rock and the screen.","Heated rock gives off gas. The reaction test needs 2 g of it."],
	"strip":["Cut dead weight off the wreck",RECOVERY,"Less weight needs less thrust and far less gas."],
	"mount":["Mount the thruster",BENCH,"Now it can lift the probe itself."],
	"hop":["Fill the tank and hop","Recovery screen for the gas, then the Power screen.","A hop takes you over rubble that the tracks cannot cross."],
	"more":["Later, if you like: more places and machines","Recovery screen and the optical view.","None of this is needed for the goal. It gives you more gas, more metal and new rock."],
	"power_off":["Switch off the eye and the heater","Power screen.","They use the most power."],
	"cell":["Build a test cell and prove it","Research screen, Experimental Cell Lab at the bottom.","A small cell shows whether these rocks hold charge before you spend good parts on a battery."],
	"battery":["Make the battery and fit it","Research screen, Experimental Cell Lab at the bottom.","It stores more energy, so you can work on after sunset."],
	"conductor":["Make a part that carries current","Research screen, with a rock sample of your own.","The job needs a part that lets current through."],
	"insulator":["Make a part that blocks current","Research screen, with a rock sample of another rock.","The battery needs one part that keeps current where it belongs."],
	"fabricator":["Build the fabricator","Recovery screen, at the crash site. An amber box in the camera view marks the spot.","It makes parts that the arm cannot, out of drilled rock."],
	"hard":["Prove a rock hard","Recovery screen for a test portion, then the Research screen.","The fabricator only works rock that stands 750 N. Softer rock would break in use."],
	"make":["Make it at the fabricator","Recovery screen, Fabricator.","This is the part your goal is about."],
	"arm":["Repair the damaged arm","Recovery screen, Fabricator.","New bearings free the arm. It then braces the wreck, and arm jobs take a third less time."],
	"instrument":["Build the instrument",BENCH,"It answers a question that the bench cannot answer yet."],
	"use":["Use it on a sample",BENCH,"This is the answer you built it for."],
	"survey":["Look around the basin for rock","Optical view, down the ramp: press B.","New rock gives you materials that the crash site does not have."],
	"mirror":["Fit the scan mirror and the fine stage","Recovery screen, Fabricator.","Each one shows you more detail, farther away."],
	"light":["Read a rock from a distance","Optical view: press R.","It tells you which rock is worth the drive."],
	"break":["Break a sample",BENCH,"The sieve sorts broken rock, so it needs some."],
}
## The most steps any project may show.
const MOST := 10
const TESTS := {"look":["inspect","electrical","thermal","tap_test"],"part":["melt","refine","qualify_electrical","form_electrical","inspect_electrical"],
	"glass":["cast_blank","qualify_lens"],"lens":["form_lens","inspect_lens","install_lens"],"filter":["measure_filter","cut_filter","install_filter","coat_filters"],
	"collector":["qualify_pv","form_collector","inspect_collector","install_collector"],"drive":["qualify_drive","install_drive"],"gas":["drop_test","outgas_test"],
	"thruster":["capture_gas","form_thruster","test_thruster"],"mount":["install_thruster"],"instrument":["install_metrology","install_xrf","calibrate_xrf","install_vibration"],"use":["scan_xrf","burn"]}
## By how the title of a step begins.
const TITLES := {"Power the CPU":"eye","Run the optical power test":"eye","Restore optics":"eye","Recover ":"sample","Collect four":"sample","Run a bounded ground trial":"drive",
	"Catch 2 g":"catch","Strip the wreck":"strip","Bake drilled":"hop","Hop flight":"hop","Drive to outcrop E":"more","Build a sun furnace":"more","Build a furnace tender":"more","Cast road wheels":"more","Refit the fan":"more",
	"Hop to outcrop D":"more","Hop the rift":"more","Switch off the eye":"power_off","Run four tests":"look","Assemble a sealed":"cell","Measure the cell":"cell","Run two charge":"cell","Check the cell":"cell",
	"Manufacture the battery":"battery","Install the battery":"battery","Make a QC-passed electrical conductor":"conductor","Make a QC-passed electrical insulator":"insulator","Build the fabricator":"fabricator",
	"Prove a rock hard":"hard","Fabricate the ":"make","Repair or replace":"arm","Make and install Optical Lens":"lens","Colour filters":"filter","Find coloured glass":"filter","Survey the basin":"survey",
	"Fit a scan mirror":"mirror","Fit the fine":"mirror","Read a rock":"light","Install the fragment":"instrument","Sort a fractured":"use","Fracture a whole":"break","Press a specimen":"use","Measure apparent density":"use"}
static func key_of(row: Dictionary, lens := false) -> String:
	var title := String(row["title"])
	for key in TESTS:
		for test in TESTS[key]:
			if title == Plan.STEP_TITLES[test]:
				return "glass" if test == "melt" and lens else key
	for lead in TITLES:
		if title.begins_with(lead):
			return TITLES[lead]
	return ""

## [{title, where, why, now, state, total, done, next}] in the order of the plan.
static func of(plan: Dictionary, item: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var rows: Array = plan["steps"]
	var known := rows.filter(func(row): return row["state"] != Plan.FUTURE)
	if known.is_empty():
		known = rows
	for row in known:
		var key := key_of(row, item.get("id", "") == "optics")
		var here: bool = row == plan["next"]
		# What the player can do now never hides among the extras.
		if key == "more" and here:
			key = ""
		var into: Dictionary = {}
		if not key.is_empty():
			for one in out:
				# The extras gather in one line wherever they come up; the rest stay in order.
				if one["key"] == key and (key == "more" or one == out[-1]):
					into = one
		if into.is_empty():
			into = {"key":key,"rows":[]}
			out.append(into)
		into["rows"].append(row)
	for one in out:
		finish(one, plan, item)
	return out

static func finish(one: Dictionary, plan: Dictionary, item: Dictionary) -> void:
	var rows: Array = one["rows"]
	var words: Array = STAGES.get(one["key"], [])
	var states: Array = rows.map(func(row): return row["state"])
	var open := rows.filter(func(row): return row["state"] not in [Plan.DONE, Plan.SKIPPED])
	one["total"] = rows.size()
	one["done"] = rows.size() - open.size()
	one["state"] = Plan.DONE if open.is_empty() else Plan.TODO
	for state in [Plan.NEXT, Plan.BLOCKED, Plan.READY, Plan.FUTURE]:
		if state in states:
			one["state"] = state
			break
	one["title"] = String(rows[0]["title"]) if words.is_empty() else String(words[0])
	if one["key"] == "sample" and String(rows[0]["title"]).begins_with("Collect four"):
		one["title"] = rows[0]["title"]
	if one["key"] == "look" and String(rows[0]["title"]).begins_with("Run four"):
		one["title"] = "Test the four rocks without harming them"
	one["where"] = "" if words.is_empty() else String(words[1])
	one["why"] = String(rows[0]["note"]) if words.is_empty() else String(words[2])
	if one["why"].is_empty():
		one["why"] = String(item.get("why", ""))
	one["next"] = plan["next"] if plan["next"] in rows else {}
	one["now"] = ""
	if open.is_empty():
		return
	var row: Dictionary = one["next"] if not one["next"].is_empty() else open[0]
	if words.is_empty():
		one["where"] = "%s screen." % row["where"] if not String(row["where"]) == "—" else "Nowhere yet: this build has no way to do it."
		if row.has("question_id"):
			one["where"] = BENCH
	if one["next"].is_empty():
		if one["key"] == "more":
			one["now"] = ", ".join(open.map(func(r): return String(r["title"]))) + "."
		return
	if row.has("question_id"):
		one["where"] = "Research screen → %s → \"%s\"" % [Plain.lot(row["lot"]), Press.label(row["question_id"], String(item.get("id", "")))]
	var note := String(row["note"])
	# The button does the setting up, so it is no obstacle worth reading about.
	if Plain.only_setup(note):
		one["state"] = Plan.NEXT
		note = note.get_slice("\n", 1) if "\n" in note else ""
	one["now"] = ("%s (%d of %d done). " % [row["title"], one["done"], one["total"]] if rows.size() > 1 else "") + ("" if note == one["why"] else Plain.note(note))

## Every open stage of every project says where and why, and the list stays short.
static func audit(entries: Array, s: Dictionary) -> Array[String]:
	var problems: Array[String] = []
	for item in entries:
		var stages := of(Plan.for_item(item, s), item)
		if stages.size() > MOST:
			problems.append("%s shows %d steps" % [item["id"], stages.size()])
		for one in stages:
			if one["state"] != Plan.DONE and (String(one["where"]).length() < 8 or String(one["why"]).length() < 8):
				problems.append("%s: \"%s\" does not say where or why" % [item["id"], one["title"]])
	return problems

static func header(stages: Array) -> String:
	return "PLAN — do these in order (%d of %d done)" % [stages.filter(func(one): return one["state"] == Plan.DONE).size(), stages.size()]

static func current(stages: Array) -> int:
	for i in stages.size():
		if not stages[i]["next"].is_empty():
			return i
	return -1
