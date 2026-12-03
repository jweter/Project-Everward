extends SceneTree
var checks:=0
var failures:=0
func check(ok: bool, label: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		printerr("PLAYER_EXPERIENCE_FAIL "+label)
func _initialize() -> void:
	call_deferred("run")
func settle() -> void:
	await process_frame
	await process_frame
func run() -> void:
	root.size=Vector2i(960,540)
	var eye=load("res://earned_eye/awakening.tscn").instantiate()
	eye.running=false
	root.add_child(eye)
	await settle()
	var t=eye.terminal
	var r=t.recovery
	check(eye.ready_for_boot and t.menu.visible and not eye.eye_online,"blind opening")
	check(t.guidance_button.text=="Restore eye","clear first action")
	var initial_energy: float=eye.sim.get_stored_energy_j()
	t.guidance_button.pressed.emit()
	check(eye.eye_online and not t.menu.visible and eye.image.visible,"explicit first eye reveals world, not opaque menu")
	check(eye.sim.get_stored_energy_j()==initial_energy and eye.sim.get_storage_used_kg()==0,"no manufactured reward")
	check(eye.status.text.contains("Tab: onboard computer"),"visible way back")
	var tab:=InputEventKey.new()
	tab.keycode=KEY_TAB
	tab.pressed=true
	Input.parse_input_event(tab)
	await settle()
	check(t.menu.visible and t.guidance_button.text=="Recovery","reopen via actual key input")
	t.guidance_button.pressed.emit()
	await settle()
	check(t.active_module=="Recovery" and not r.action.disabled,"first recovery reachable")
	for dimensions in [Vector2i(960,540),Vector2i(1280,720)]:
		root.size=dimensions
		await settle()
		var screen:=Rect2(Vector2.ZERO,Vector2(dimensions))
		for module in ["Engineering","Power","Recovery","Research","Observe","Hardware","Knowledge","Materials","Diagnostics"]:
			t.show_module(module)
			await settle()
			check(screen.encloses(t.menu.get_global_rect()) and screen.encloses(t.module_tabs.get_global_rect()) and screen.encloses(t.guidance_button.get_global_rect()),"pinned navigation fits "+module+" "+str(dimensions))
			var targets: Array[Control]=[]
			if module=="Recovery":
				targets.assign([r.action,r.pause_button,r.tool_button,r.research_button,r.recharge_button,r.recharge_batch_button])
			elif module=="Research":
				targets.assign([t.research_stage,t.research_run,t.cell_lab.assembly_button,t.cell_lab.run_button,t.cell_lab.pack_button])
			for target in targets:
				t.module_scroll.ensure_control_visible(target)
				await settle()
				check(t.module_scroll.get_global_rect().encloses(target.get_global_rect()),"reachable by scroll "+target.text+" "+str(dimensions))
	t.show_module("Recovery")
	r.action.pressed.emit()
	t.refresh()
	check(t.guidance_button.text=="View eye","acquisition has view action")
	t.guidance_button.pressed.emit()
	check(not t.menu.visible,"observe acquisition without menu")
	for i in range(600):
		eye.step(0.25)
		if r.state in ["complete","blocked"]:
			break
	check(r.state=="complete" and eye.sim.get_inventory_kg(r.LOT)==0.42,"first acquisition with terminal hidden")
	t.toggle()
	check(t.guidance_button.text=="Research","acquired material leads to investigation")
	t.guidance_button.pressed.emit()
	check(t.active_module=="Research","guidance navigates, does not run science")
	check(eye.sim.get_research_knowledge().size()==1,"only physical receipt")
	check(eye.hibernate(),"hibernate by explicit command")
	t.refresh()
	check(t.guidance_button.text=="Power" and not eye.eye_online,"hibernate explains recovery")
	eye.queue_free()
	print("PLAYER_EXPERIENCE_", "PASS" if failures==0 else "FAIL"," checks=",checks)
	quit(0 if failures==0 else 1)
