extends SceneTree
const Scene = preload("res://earned_eye/awakening.tscn")
var failures:=0
var checks:=0
func check(ok: bool, reason: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		printerr("HARDWARE_FAIL "+reason)
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var directory:=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--hardware-fixture-dir="):
			directory=arg.trim_prefix("--hardware-fixture-dir=")
	if directory.is_empty():
		printerr("HARDWARE_FAIL supply fixtures produced by experimental_cell_native_smoke.gd")
		quit(1)
		return
	var eye=Scene.instantiate()
	eye.running=false
	get_root().add_child(eye)
	var hardware: Node3D=eye.installed_hardware
	if not eye.ready_for_boot or hardware==null:
		printerr("HARDWARE_FAIL actual core mounts unavailable")
		quit(1)
		return
	var t: CanvasLayer=eye.terminal
	check(hardware.mounts.size()==6 and hardware.core.is_ancestor_of(hardware.parts["tray"]) and hardware.core.is_ancestor_of(hardware.parts["battery"]),"mounts are attached to actual core")
	check(hardware.mounts["tray"].position.distance_to(hardware.mounts["battery"].position)>0.4,"distinct sockets")
	check(hardware.parts["tray"].find_children("*","MeshInstance3D",true,false).size()>=3 and hardware.parts["battery"].find_children("*","MeshInstance3D",true,false).size()>=3,"renderable part assemblies")
	check(not hardware.parts["tray"].visible and not hardware.parts["battery"].visible,"opening has no unearned auxiliary parts")
	var built_at_start: int=hardware.parts.size()
	t.show_module("Hardware")
	check(not t.hardware_view.screen.visible,"blind inspection withheld")
	var start: String=eye.sim.save_json()
	var banked:=FileAccess.get_file_as_string(directory.path_join("banked.json"))
	var installed:=FileAccess.get_file_as_string(directory.path_join("installed.json"))
	check(not banked.is_empty() and eye.sim.load_json(banked),"load physically manufactured but banked module")
	eye._refresh()
	t.refresh()
	check(not hardware.parts["battery"].visible and hardware.installed.is_empty(),"banked battery not mounted")
	check(not installed.is_empty() and eye.sim.load_json(installed),"load earned installed module")
	eye._refresh()
	t.refresh()
	check(hardware.parts["battery"].visible and not hardware.parts["tray"].visible,"only installed battery appears")
	check(hardware.installed["battery"]["lot"]==eye.sim.get_test_cells()[0]["module_lot"] and hardware.parts["battery"].get_meta("installed_lot")==hardware.installed["battery"]["lot"],"native lot identity attached")
	check(hardware.installed["battery"]["capacity_j"]>50000.0 and absf(hardware.installed["battery"]["mass_kg"]-0.53756)<0.000001,"actual native capacity and mass")
	check(t.hardware_view.screen.visible and t.hardware_view.status.text.contains("kJ reserve capacity"),"engineering reconstruction displays capacity")
	# Loss of any terminal inspection prerequisite must survive stale UI signals.
	var view: VBoxContainer=t.hardware_view
	view.adjust_zoom(0.8)
	var original_zoom: float=view.zoom_factor
	view.present(true,false)
	check(not view.screen.visible and view.zoom_in_button.disabled and view.zoom_out_button.disabled and view.reset_view_button.disabled,"power loss withholds view and disables camera controls")
	view.zoom_in_button.pressed.emit()
	view.zoom_out_button.pressed.emit()
	view.reset_view_button.pressed.emit()
	view.xrf_focus.toggled.emit(true)
	check(not view.screen.visible and view.feed.render_target_update_mode==SubViewport.UPDATE_DISABLED and is_equal_approx(view.zoom_factor,original_zoom),"stale controls cannot restore unavailable hardware inspection")
	view.present(true,true)
	check(view.screen.visible and not view.zoom_in_button.disabled and not view.reset_view_button.disabled,"restored inspection enables controls")
	view.present(false,true)
	view.xrf_focus.toggled.emit(true)
	view.zoom_in_button.pressed.emit()
	check(not view.screen.visible and view.feed.render_target_update_mode==SubViewport.UPDATE_DISABLED,"closed module stays inactive after stale signals")
	view.present(true,true)
	view.reset_view_button.pressed.emit()
	check(view.screen.visible and is_equal_approx(view.zoom_factor,1.0),"reset works when inspection is available")
	var before: String=eye.sim.save_json()
	for i in range(10):
		t.refresh()
	check(eye.sim.save_json()==before and hardware.parts.size()==built_at_start,"repeated view refresh neither spends nor creates")
	var shoulder: Node3D=hardware.core.get_parent().find_child("ShoulderPivot",true,false)
	var pose: Transform3D=hardware.parts["battery"].global_transform
	shoulder.rotate_y(0.25)
	check(hardware.parts["battery"].global_transform.is_equal_approx(pose),"arm motion does not move installed module")
	shoulder.rotate_y(-0.25)
	t.menu.hide()
	check(not t.hardware_view.screen.visible and t.hardware_view.feed.render_target_update_mode==SubViewport.UPDATE_DISABLED,"hidden view stops rendering")
	t.menu.show()
	check(eye.sim.load_json(banked),"reload banked checkpoint")
	t.refresh()
	check(not hardware.parts["battery"].visible and not hardware.parts["battery"].has_meta("installed_lot"),"rollback removes installed geometry")
	check(eye.sim.load_json(installed),"restore installed checkpoint")
	t.refresh()
	check(hardware.parts["battery"].visible,"restored receipt reattaches part")
	check(eye.sim.load_json(start),"restore opening")
	eye._refresh()
	t.refresh()
	check(hardware.installed.is_empty() and not hardware.parts["battery"].visible and not t.hardware_view.screen.visible,"opening rollback clears parts and image")
	eye.queue_free()
	print("HARDWARE_", "PASS" if failures==0 else "FAIL"," checks=",checks)
	quit(0 if failures==0 else 1)
