extends SceneTree
const Record:=preload("res://earned_eye/survey_evidence.gd")
const G:="crash-crag-g"
const H:="crash-crag-h"
const U:="crash-crag-u"
class Fixture extends RefCounted:
	var sites: Dictionary={G: {"remaining_kg":40}, H: {"remaining_kg":40}}
	var optical: Dictionary={}
	var assays: Dictionary={}
	func get_outcrop(id: String)->Dictionary: return sites.get(id,{})
	func get_body_center(id: String)->PackedFloat64Array: return PackedFloat64Array([0,12,0]) if sites.has(id) else PackedFloat64Array()
	func get_basin_survey()->Dictionary: return {"found":[{"id":G,"appearance":"pale"},{"id":H,"appearance":"dark"}]}
	func get_rock_light(id: String)->Dictionary: return optical.get(id,{"blocker":"colour filter required"})
	func get_bulk_degas(id: String)->Dictionary: return assays.get(id,{"measured":false,"gas_fraction":0.98})
var failures:=0
var checks:=0
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		failures+=1
		printerr("SURVEY_EVIDENCE_FAIL ",label)
func _initialize()->void: run.call_deferred()
func run()->void:
	var f:=Fixture.new()
	var ids: Array=[G,H,U]
	check(Record.report(f,ids,U).is_empty(),"undiscovered crag never appears")
	var known: Array=[{"id":H},{"id":G}]
	check(Record.preferred_light_target(known,G)["id"]==G,"selected site stays optical target even when another is first")
	check(Record.preferred_light_target(known,U).is_empty() and Record.preferred_light_target(known,"").is_empty(),"helper returns no match for unregistered or cleared selection")
	var a:=Record.report(f,ids,G)
	check(a.contains("pale") and a.contains("not measured") and a.contains("colour filter required") and not a.contains("98"),"appearance is known but unmeasured assay is not leaked")
	f.optical[G]={"reading":{"gas":0.12,"gas_error":0.05,"clear":0.44,"clear_error":0.10}}
	f.optical[H]={"reading":{"gas":0.10,"gas_error":0.03,"clear":0.54,"clear_error":0.12}}
	a=Record.report(f,ids,G)
	check(a.contains("12.0% ± 5.0 percentage points") and a.contains("intervals overlap"),"uncertain optical screen is explicitly comparable but not ranked")
	f.optical[H]["reading"]["gas"]=0.30
	a=Record.report(f,ids,G)
	check(a.contains("other site's estimated gas interval is higher"),"separated optical intervals provide bounded comparison")
	f.assays[G]={"measured":true,"gas_fraction":0.106}
	a=Record.report(f,ids,G)
	check(a.contains("10.60%") and a.contains("12.0% ± 5.0") and a.contains("Composition, hardness and conduction are not established"),"actual bake is distinct evidence")
	check(a.contains("Optical gas range: 7.0% to 17.0%."),"show the interval used for comparison")
	for pair in [[0.02,"0.0% to 7.0%"],[0.98,"93.0% to 100.0%"]]:
		f.optical[G]["reading"]["gas"]=pair[0]
		check(Record.report(f,ids,G).contains(pair[1]),"clip gas range to physical limits")
	f.optical[G]["reading"]["gas"]=-0.2
	check(Record.report(f,ids,G).contains("partial or invalid") and not Record.report(f,ids,G).contains("-20.0%") and Record.report(f,ids,G).contains("apparent clarity"),"invalid gas estimate withheld while valid clarity remains visible")
	f.assays[G]={"measured":true,"gas_fraction":1.5}
	check(Record.report(f,ids,G).contains("invalid measurement record"),"invalid native assay record withheld rather than called absent")
	check(Record.interval({"gas":0.02,"gas_error":0.05},"gas").is_equal_approx(Vector2(0,0.07)),"interval is bounded by physical fraction")
	print("SURVEY_EVIDENCE ",checks-failures,"/",checks)
	quit(0 if failures==0 else 1)
