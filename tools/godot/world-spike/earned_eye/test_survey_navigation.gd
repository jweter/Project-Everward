extends SceneTree
const Nav := preload("res://earned_eye/survey_navigation.gd")
const Hud := preload("res://earned_eye/camera_hud.gd")
const E := "crash-outcrop-e"
const G := "crash-crag-g"
const U := "crash-crag-u"
class NativeView extends RefCounted:
	var deposits := {E: {"remaining_kg": 40.0}}
	var centers := {E: PackedFloat64Array([8,11,-3.8])}
	func get_outcrop(id: String) -> Dictionary: return deposits.get(id,{})
	func get_body_center(id: String) -> PackedFloat64Array: return centers.get(id,PackedFloat64Array())
var checks := 0
var failures := 0
func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("NAVIGATION_FAIL ",label)
func _initialize() -> void:
	run.call_deferred()
func run() -> void:
	var sim := NativeView.new()
	var nav := Nav.new()
	root.add_child(nav)
	var allowed: Array = [E,G,U]
	check(Nav.registered(sim,allowed,G).is_empty(),"authored but unsurveyed rock is not a waypoint")
	sim.centers[G]=PackedFloat64Array([-9,20.5,-3.75])
	check(Nav.registered(sim,allowed,G).is_empty(),"a body alone is not a registered deposit")
	sim.deposits[G]={"remaining_kg":40.0}
	check(Nav.registered(sim,[E],G).is_empty(),"non-basin IDs refused")
	var origin:=Vector2(0,12)
	nav.present(sim,allowed,true,Vector2.ZERO,0.0,false,false)
	check(not nav.ids.has(E),"preseeded outcrop E stays undiscovered on the spine")
	nav.present(sim,allowed,true,origin,0.0,true,true)
	check(nav.picker.item_count==3 and nav.selected_id.is_empty(),"only no-waypoint and registered deposits offered")
	nav.picker.select(2)
	nav.picker.item_selected.emit(2)
	check(nav.selected_id==G,"choose registered crag by stable ID")
	var saved_deposits: Dictionary=sim.deposits.duplicate(true)
	var saved_centers: Dictionary=sim.centers.duplicate(true)
	nav.present(sim,allowed,true,origin,0.0,true,true)
	check(nav.detail.text.contains("Crag G") and nav.detail.text.contains("right"),"live native bearing and target")
	check(nav.detail.text.contains("not a cleared route"),"does not imply safe routing")
	check(sim.deposits==saved_deposits and sim.centers==saved_centers,"selection and refresh do not change native world")
	nav.present(sim,allowed,false,origin,0.0,true,true)
	nav.picker.item_selected.emit(1)
	check(not nav.visible and nav.selected_id==G and nav.picker.disabled,"offline stale selection ignored")
	nav.present(sim,allowed,true,origin,180.0,true,true)
	check(nav.picker.selected==2 and nav.detail.text.contains("left"),"restore selection and update heading")
	sim.deposits[U]={"remaining_kg":40.0}
	sim.centers[U]=PackedFloat64Array([-5,61,-3.75])
	nav.present(sim,allowed,true,origin,180.0,true,true)
	check(nav.selected_id==G and nav.picker.item_count==4,"new survey does not steal selection")
	var far:=Nav.registered(sim,allowed,U)
	check(Nav.hint(far,origin,0.0,true,true).contains("across the rift"),"far side warning")
	check(not Nav.hint(far,Vector2(-5,55),90.0,true,true).contains("across the rift"),"same side not warned of crossing")
	check(Nav.hint(Nav.registered(sim,allowed,G),Vector2(0,55),0.0,true,true).contains("across the rift"),"return trip warning")
	check(Nav.hint(far,origin,0.0,false,false).contains("ramp"),"spine approach is not a direct route")
	sim.deposits[G]["remaining_kg"]=0.0
	nav.present(sim,allowed,true,origin,0.0,true,true)
	check(nav.detail.text.contains("exhausted") and nav.picker.get_item_text(2).contains("exhausted"),"exhausted deposit not a useful mining destination")
	sim.deposits.erase(G)
	nav.present(sim,allowed,true,origin,0.0,true,true)
	check(nav.selected_id.is_empty() and nav.picker.selected==0,"rollback removes stale waypoint")
	check(is_equal_approx(Nav.bearing(Vector2(0,1),0.0),90.0) and is_equal_approx(Nav.bearing(Vector2(0,-1),0.0),-90.0),"native right/left conventions")
	check(is_equal_approx(Nav.bearing(Vector2(-1,0),170.0),10.0),"wrap across heading seam")
	var crop := Nav.visible_feed(Rect2(-200,0,1200,600),Vector2(800,600))
	check(crop==Rect2(0,0,800,600),"wide source is clipped to visible viewport")
	check(Nav.visible_feed(Rect2(0,-200,960,940),Vector2(960,540))==Rect2(0,0,960,540),"tall source is clipped to visible viewport")
	var rows: Array[Rect2] = [Rect2(0,110,170,20)]
	var slot := Nav.edge_slot(Rect2(0,110,170,20),rows,10,200)
	check(slot.has_area() and not rows[0].intersects(slot) and slot.end.y<=200,"edge label stays visible after collision")
	check(not Nav.edge_slot(Rect2(0,110,170,20),rows,10,20).has_area(),"cramped view falls back to persistent HUD")
	check(Nav.hint(far,origin,0.0,true,true).contains("rift") and Nav.hint(far,Vector2(-5,58),90.0,true,true,true).contains("in arm reach"),"native arm reach supersedes centre navigation")
	var hud:=Hud.new()
	root.add_child(hud)
	hud.present("FORWARD VIEW",{},1.0,"SAMPLE RECEIPT",[],"WAYPOINT: Crag U")
	check(hud.navigation.visible and hud.message.text=="SAMPLE RECEIPT","waypoint never replaces work feedback")
	hud.present("FORWARD VIEW",{},1.0,"HIBERNATION",[])
	check(not hud.navigation.visible and hud.message.text=="HIBERNATION","offline HUD removes guidance")
	nav.queue_free()
	hud.queue_free()
	print("SURVEY_NAVIGATION ",checks-failures,"/",checks)
	quit(0 if failures==0 else 1)
