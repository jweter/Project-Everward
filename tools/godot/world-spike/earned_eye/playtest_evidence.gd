extends RefCounted
## Lets an earned-eye test script run as a desktop playtest mode
## (tools/godot/playtest/run_playtest.py). With `-- --playtest=<mode>
## --out=<fresh absolute dir>` the script's own checks are written to
## <out>/report.json through evidence.gd; without those arguments nothing
## changes and the script stays an ordinary headless test.
const Evidence = preload("res://evidence.gd")

var evidence: RefCounted
var out_dir := ""
var refused := ""

## Returns null when the script was not started as a playtest mode.
static func open(mode: String) -> RefCounted:
	var args := OS.get_cmdline_user_args()
	if not ("--playtest=" + mode) in args:
		return null
	var e = new()
	for arg in args:
		if arg.begins_with("--out="):
			e.out_dir = arg.substr(6)
	if e.out_dir.is_empty() or not e.out_dir.is_absolute_path():
		e.refused = "absolute --out directory required"
	elif DirAccess.make_dir_recursive_absolute(e.out_dir) != OK:
		e.refused = "--out directory could not be created"
	elif not DirAccess.open(e.out_dir).get_files().is_empty():
		e.refused = "--out directory already holds files"
	if not e.refused.is_empty():
		printerr("PLAYTEST_REFUSED " + mode + ": " + e.refused)
	else:
		e.evidence = Evidence.new(mode, args)
	return e

func check(label: String, ok: bool, detail: String = "earned-eye scenario") -> void:
	if evidence != null:
		evidence.check(label, ok, detail)

func precondition(label: String, ok: bool, detail: String = "") -> void:
	if evidence != null:
		evidence.precondition(label, ok, detail)

## Writes report.json. Exit code 2 from a test means its environment was not
## available, which makes the run INCONCLUSIVE rather than a game failure.
func finish(exit_code: int) -> void:
	if evidence == null:
		return
	if exit_code == 2:
		evidence.precondition("test environment available", false, "the script stopped before its checks could run")
	evidence.finish(out_dir)
