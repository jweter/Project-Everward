extends RefCounted
## D11: name what a Research step uses up or commits, and which other routes
## it rules out, while it is selected and before the player runs it. Text only; the simulation's own
## material rules are unchanged and still decide what is possible.

const INSTRUMENT_PARTS := ["install_metrology","install_xrf","install_fragment_screen"]
const WARNINGS := {
	"refine":"Uses up the intact specimen. Afterwards no intact-sample tests (load, density, casting) are possible on it.",
	"cast_blank":"Uses up the intact specimen to cast a blank. It can no longer be refined.",
	"compact_fine":"Uses up the loose fine fraction to press a coupon (mass is kept).",
	"compact_coarse":"Uses up the loose coarse fraction to press a coupon (mass is kept).",
	"qualify_electrical":"Commits this refined lot to the electrical route. It can no longer become a storage tray.",
	"qualify_tray":"Commits this refined lot to the tray route. It can no longer become an electrical part.",
	"form_electrical":"Uses up the refined stock to form one electrical part.",
	"form_tray":"Uses up the refined stock to form the storage tray.",
	"install_tray":"Installs the tray permanently.",
	"form_collector":"Turns the electrical part into a solar collector. It can no longer become a ground drive or an instrument.",
	"install_collector":"Installs the collector permanently.",
	"install_drive":"Uses up the electrical part in the ground drive. It can no longer become a solar collector or an instrument.",
	"install_metrology":"Uses up the electrical part in the metrology attachment. It can no longer become a solar collector or ground drive.",
	"install_xrf":"Uses up the electrical part in the XRF prototype. It can no longer become a solar collector or ground drive.",
	"install_vibration":"Uses up the electrical part in the vibration sensor. It can no longer become a solar collector, ground drive or other instrument.",
	"form_lens":"Uses 20 g of the cast blank to grind one lens (12 g lens, 8 g scrap kept).",
	"install_lens":"Installs the lens permanently on the optical head.",
	"install_fragment_screen":"Uses up the electrical part in the fragment screen. It can no longer become a solar collector or ground drive.",
}
## Steps that leave the mass but close other routes for this specimen.
const CHANGES := {
	"crush":"It may break for good. A broken specimen can no longer be cast, refined or built into a battery cell. Do the tests that keep it whole first.",
	"higher_load":"It may break for good. A broken specimen can no longer be cast, refined or built into a battery cell.",
	"melt":"Heating it to its limit ends its untreated state, so it can no longer go into a battery cell. Casting and refining need this test.",
	"capture_gas":"Drying a whole specimen ends its untreated state, so it can no longer go into a battery cell. Fragments that were baked can no longer be sorted by the fragment screen.",
}
# Steps that spend the one formed electrical part on a different goal.
const CONFLICTS := {
	"solar":["install_drive"] + INSTRUMENT_PARTS,
	"propulsion":["form_collector"] + INSTRUMENT_PARTS,
	"instrument:metrology":["form_collector","install_drive","install_xrf","install_fragment_screen"],
	"instrument:xrf":["form_collector","install_drive","install_metrology","install_fragment_screen"],
	"instrument:fragments":["form_collector","install_drive","install_metrology","install_xrf"],
}

static func consumes(question_id: String) -> bool:
	return WARNINGS.has(question_id) or CHANGES.has(question_id)

static func run_label(question_id: String) -> String:
	return "Run selected experiment" + (" (uses up material)" if WARNINGS.has(question_id) else " (changes the specimen)" if CHANGES.has(question_id) else "")

## Full warning for a step, naming the lot and any clash with the active project.
static func warning(question_id: String, lot: String, active_project_id: String = "", active_title: String = "", last_untreated: bool = false) -> String:
	if not consumes(question_id):
		return ""
	var text := "WARNING — %s: %s" % [lot, WARNINGS.get(question_id, CHANGES.get(question_id, ""))]
	if last_untreated:
		text += " This is your last untreated specimen: cut or collect another one first if you still need one."
	if CONFLICTS.get(active_project_id, []).has(question_id):
		text += " This works against your active project (%s)." % active_title
	return text
