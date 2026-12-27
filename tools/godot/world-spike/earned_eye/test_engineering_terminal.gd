extends SceneTree
const Scene = preload("res://earned_eye/earned_eye.tscn")
const Planner = preload("res://earned_eye/engineering_planner.gd")
const Browser = preload("res://earned_eye/project_browser.gd")
const Needs = preload("res://earned_eye/part_needs.gd")
const Dependencies = preload("res://earned_eye/engineering_dependencies.gd")
var checks := 0
var failures := 0
## Desktop playtest mode "engineeringtest" (tools/godot/playtest/run_playtest.py).
const PlaytestEvidence = preload("res://earned_eye/playtest_evidence.gd")
var playtest: RefCounted = PlaytestEvidence.open("engineeringtest")
func finish_playtest(code: int) -> void:
	if playtest != null:
		playtest.finish(code)
	quit(code)
func check(ok: bool, label: String) -> void:
	checks += 1
	if playtest != null:
		playtest.check(label, ok)
	if not ok:
		failures += 1
		printerr("TERMINAL_FAIL " + label)
func index_for(t: CanvasLayer, id: String) -> int:
	for i in t.entries.size():
		if t.entries[i]["id"] == id:
			return i
	return -1
func _initialize() -> void:
	call_deferred("run")
## The projects from top to bottom, as drawn, whatever holds them.
func drawn(b: Browser) -> Array:
	var ids := b.buttons.keys()
	var at := b.list.find_children("*", "Button", true, false).filter(func(n): return n in b.buttons.values())
	return at.map(func(n): return ids[b.buttons.values().find(n)])
## Choosing an order reorders the whole list on screen, across the groups.
func order_checks() -> void:
	var b := Browser.new()
	root.add_child(b)
	var i := 0
	for spec in [["done", "Alpha", Browser.DONE, "Completed projects", 4, 4], ["later", "Echo", Browser.FUTURE, "Future engineering opportunities", 1, 2],
			["blocked", "Delta", Browser.RESEARCH, "Power generation", 5, 8], ["bare", "Foxtrot", Browser.RESEARCH, "Energy storage", 0, 0],
			["ready", "Charlie", Browser.AVAILABLE, "Manufacturing", 0, 5], ["near", "Bravo", Browser.SETUP, "Sensors", 1, 2]]:
		b.rows.append({"id": spec[0], "title": spec[1], "lot": "", "method": "", "status": spec[2], "group": spec[3], "score": 1, "done": spec[4], "total": spec[5], "order": i, "step": "", "next": "", "next_lot": ""})
		i += 1
	b.rebuild()
	check(drawn(b) == ["near", "blocked", "bare", "ready", "later", "done"], "by type, the list keeps its groups: %s" % [drawn(b)])
	for spec in [["Most important first", ["blocked", "bare", "ready", "near", "later", "done"]], ["Ready first", ["ready", "near", "blocked", "bare", "later", "done"]],
			["Fewest steps left", ["near", "blocked", "ready", "bare", "later", "done"]], ["Closest to finished", ["blocked", "near", "ready", "bare", "later", "done"]],
			["Name", ["done", "near", "ready", "blocked", "later", "bare"]]]:
		b.sorting.select(Browser.SORTS.find(spec[0]))
		b.sorting.item_selected.emit(b.sorting.selected)
		check(drawn(b) == spec[1], "%s puts the whole list in that order: %s" % [spec[0], drawn(b)])
		check(b.list.find_children("*", "FoldableContainer", true, false).is_empty(), "%s hides nothing in a folded group" % spec[0])
	b.sorting.select(0)
	b.sorting.item_selected.emit(0)
	check(not b.list.find_children("*", "FoldableContainer", true, false).is_empty(), "the groups come back")
	b.queue_free()
## The rock a part needs: one tested sample speaks for all of its rock.
func needs_checks() -> void:
	var records := [{"lot":"crash-outcrop-b-portion-01","electrical_kind":"conductor","electrical_qc_pass":true,"electrical_stage_count":3,"no_fracture_at_n":750.0},
		{"lot":"crash-outcrop-a-portion-01","fracture_at_n":750.0},{"lot":"crash-outcrop-a-portion-02"},{"lot":"awakening-lot-02-fresh-01","phase_melted":false},{"lot":"awakening-lot-02-fresh-02"},{"lot":"awakening-lot-04"}]
	var current := Needs.rocks("conductor", records)
	check(current == {"fits":["Outcrop B"],"left":["Outcrop A","Specimen 4"],"out":["Specimen 2"]}, "rocks that fit, are left and are out: %s" % current)
	check(Needs.rocks("hard", records) == {"fits":["Outcrop B"],"left":[],"out":["Outcrop A"]}, "loose stones do not count as hard rock")
	check(Needs.hunt("solar", records) == "" and Needs.hunt("optics", records).contains("2 rocks left") == false and Needs.hunt("optics", records).contains("clear glass"), "the card hunts only while no rock fits: " + Needs.hunt("optics", records))
	check(Browser.Plan.Planner.optional("instrument:burn") and not Browser.Plan.Planner.optional("propulsion"), "the reaction cell is optional, the drive is not")
	var used := Browser.Plan.Planner.lab_part_projects({"fabricator":{"reaction_cell":true},"campaign_research":[{"lot":"a","reaction_test_tick":5,"questions":[]},{"lot":"b","questions":[{"id":"burn","state":"ready"}]}]})
	check(used.size() == 1 and used[0]["state"] == "PROTOTYPE INSTALLED" and not used[0].has("question_id"), "one reaction test finishes the project, however many samples there are")
## Grouping, badges, search and sorting of the project list.
func browser_checks(t: CanvasLayer) -> void:
	var b: Browser = t.projects
	t.show_module("Engineering")
	var row: Dictionary = b.rows.filter(func(r): return r["id"] == "optics")[0]
	check(row["status"] == Browser.AVAILABLE and b.buttons["optics"].text == "Improve your view", "the list shows full names, with the status on a badge")
	check(b.buttons["optics"].autowrap_mode != TextServer.AUTOWRAP_OFF, "long names wrap")
	check(b.rows.all(func(r): return r["group"] in Browser.GROUPS and Browser.STATUSES.has(r["status"])), "every project has a group and a known status")
	b.search.text = "battery"
	b.rebuild()
	check(b.buttons.keys() == ["battery"], "search narrows the list")
	b.search.text = "lens"
	b.rebuild()
	check(b.buttons.has("optics"), "the view project is found by what it makes")
	b.search.text = ""
	b.rebuild()
	var before: Node = b.buttons["battery"]
	b.buttons["battery"].pressed.emit()
	t.refresh()
	check(t.inspected_id == "battery" and b.buttons["battery"].button_pressed and b.buttons["battery"] == before, "a refresh keeps the selection and the list")
	b.inspected.emit("optics")
	# Statuses that need more than a blind start.
	var plan := func(state, note): return {"next": {"state": state, "note": note, "lot": "a-lot"}, "steps": []}
	var item := {"id": "research:a-lot", "lot": "a-lot", "title": "Investigate phase transition [a-lot]", "question_id": "melt", "state": "RESEARCH BLOCKED", "requirements": ""}
	check(Browser.status_of(item, plan.call("blocked", "Seat the specimen at zero load")) == Browser.SETUP, "an empty fixture is setup, not a failure")
	check(Browser.status_of(item, plan.call("blocked", "12.0 kJ needed")) == Browser.RESOURCES, "a flat battery is a missing resource")
	check(Browser.status_of(item, plan.call("blocked", "Measure resistance first")) == Browser.RESEARCH, "an open question is research")
	check(Browser.status_of(item, plan.call("blocked", "x"), "a-lot") == Browser.RUNNING, "a running test shows as in progress")
	check(Browser.status_of({"id": "endurance", "state": "CRITICAL"}, {}) == Browser.CRITICAL and Browser.status_of({"id": "endurance", "state": "POWER DEFICIT"}, {}) == Browser.AVAILABLE, "only a real emergency is red")
	check(Browser.status_of({"id": "arm", "state": "RESEARCH REQUIRED"}, {"steps": [{"state": "future"}], "next": {}}) == Browser.FUTURE, "what the game cannot do yet says so")
	check(Browser.status_of({"id": "instrument:burn", "state": "RESEARCH REQUIRED"}, {"steps": [], "next": {"state": "next", "module": "Recovery"}}) == Browser.AVAILABLE, "a lab part you can build is not future work")
	check(Browser.method_of(item) == "Investigate phase transition", "specimen research goes under its method")
	var own := Browser.new()
	root.add_child(own)
	var entries: Array = []
	for lot in ["awakening-lot-10", "crash-outcrop-a-cut-01"]:
		entries.append({"id": "research:" + lot, "lot": lot, "title": "Investigate phase transition [%s]" % lot, "question_id": "melt", "state": "RESEARCH BLOCKED", "score": 60, "requirements": "", "why": ""})
	entries.append({"id": "arm", "title": "Manipulator recovery", "state": "RESEARCH REQUIRED", "score": 90, "requirements": "", "why": ""})
	own.present(entries, {"eye_online": true, "campaign_research": [{"lot": "x", "provenance": "physical intake receipt"}]}, "", "")
	check(own.buttons["research:crash-outcrop-a-cut-01"].text == "Outcrop A, sample 1", "two specimens under one method show their full names")
	check(own.list.get_child_count() == 2 and own.list.get_child(1).title.begins_with("Future") and own.list.get_child(1).folded, "future work sits last, folded")
	check(own.best_step().is_empty(), "no step is praised when none helps two projects")
	for spec in [["battery", "Make a conductor", "a-lot"], ["vibration", "Make a conductor", "a-lot"], ["solar", "Make a conductor", "b-lot"]]:
		own.rows.append({"id": spec[0], "title": spec[0], "lot": "", "method": "", "status": Browser.AVAILABLE, "group": "Energy storage", "score": 1, "done": 0, "total": 1, "order": 9,
			"step": Browser.step_key({"next": {"title": spec[1], "lot": spec[2]}}), "next": spec[1], "next_lot": spec[2]})
	own.rebuild()
	check(own.best_step().get("projects") == ["battery", "vibration"] and own.summary.text.contains("2 projects at once: Make a conductor (a-lot)."), "the step that helps the most projects is named: " + own.summary.text)
	own.rows.resize(own.rows.size() - 3)
	own.sorting.select(Browser.SORTS.find(Browser.BY_NAME))
	own.rebuild()
	check(own.visible_rows()[0]["id"] == "research:awakening-lot-10", "sorting by name")
	own.sorting.select(0)
	own.filter.select(1 + Browser.STATUSES.keys().find(Browser.FUTURE))
	own.rebuild()
	check(own.buttons.keys() == ["arm"] and not own.list.get_child(0).folded, "a status filter opens what it finds")
	own.search.text = ""
	own.filter.select(0)
	# The view project leaves the list only when all four upgrades are fitted.
	var seeing := {"ready": true, "eye_online": true, "campaign_research": []}
	for stage in [[{}, []], [{"installed": true, "mirror": 0}, []], [{"installed": true, "mirror": 0}, ["red", "green", "blue"]], [{"installed": true, "mirror": 1}, ["red", "green", "blue"]], [{"installed": true, "mirror": 2}, ["red"]]]:
		seeing["optical_lens"] = stage[0]
		seeing["colour_filters"] = {"bands": stage[1]}
		own.present(Planner.recommend(seeing), seeing, "", "")
		var view: Dictionary = own.rows.filter(func(r): return r["id"] == "optics")[0]
		check(view["group"] == "Sensors" and view["status"] in [Browser.AVAILABLE, Browser.SETUP], "the view project stays listed at %s: %s" % [stage, view["status"]])
	seeing["colour_filters"] = {"bands": ["red", "green", "blue"]}
	own.present(Planner.recommend(seeing), seeing, "", "")
	check(own.rows.filter(func(r): return r["id"] == "optics")[0]["group"] == "Completed projects", "all four view upgrades fitted: the project is complete")
	own.queue_free()
	order_checks()
	var tip := Label.new()
	tip.theme_type_variation = "TooltipLabel"
	tip.text = "A long explanation that would run off the side of the screen. ".repeat(6)
	root.add_child(tip)
	check(tip.get_combined_minimum_size().x <= t.Look.TOOLTIP_WIDTH + 1.0, "long tooltips wrap")
	tip.queue_free()
func run() -> void:
	var eye = Scene.instantiate()
	eye.running = false
	get_root().add_child(eye)
	var t: CanvasLayer = eye.terminal
	check(eye.ready_for_boot and t != null, "native scene and terminal mounted")
	if not eye.ready_for_boot or t == null:
		finish_playtest(1)
		return
	t.refresh()
	check(t.menu.visible and not eye.image.visible, "usable before first eye")
	check(t.entries.size() == 6 and t.projects.rows.size() == 6, "six selectable projects")
	check(t.entries[0]["id"] == "optics", "blind start prioritizes perception")
	browser_checks(t)
	check(t.chosen_id.is_empty(), "recommendation does not auto-select")
	var before: String = eye.sim.save_json()
	t.inspect_index(index_for(t,"battery"))
	t.select_button.pressed.emit()
	check(t.chosen_id == "battery" and t.selected_label.text.contains("Additional battery"), "player selects battery")
	check(t.detail.text.contains("Four rocks become a test cell") and t.detail.text.contains("No fabricator is needed"), "the battery page says what it takes")
	check(not t.detail.text.contains("PREREQUISITE EVIDENCE") and not t.detail.text.contains("manufacturing equipment"), "the page lists only steps the player can do")
	check(not t.research_link.visible, "no fabricated research link without candidate")
	check(t.plan_box.get_children().any(func(line): return String(line.text).begins_with("Do these in order")) and t.current_plan["steps"].size() >= 3, "battery shows an ordered plan")
	var said: Array = t.plan_box.get_children().map(func(line): return String(line.text))
	check(said.any(func(line): return line.begins_with("IT NEEDS: rock that carries current")) and said.any(func(line): return line.begins_with("IT NEEDS: rock that blocks current")), "the plan says first which rock it needs")
	needs_checks()
	check(t.selected_label.text.contains("Additional battery"), "active project label still names the project")
	var empty_graph := Dependencies.for_project("battery", {})
	check(empty_graph["valid"] and empty_graph["recorded"] == 0 and empty_graph["next"].is_empty(), "unknown facts do not satisfy prerequisites")
	var cycle := {"a":Dependencies.node("a","A",["b"],"EVIDENCE RECORDED",""),"b":Dependencies.node("b","B",["a"],"EVIDENCE RECORDED","")}
	check(not Dependencies.resolve("a",cycle)["valid"], "cycle fails closed")
	check(not Dependencies.resolve("missing",cycle)["valid"], "missing dependency fails closed")
	var graph := Dependencies.catalog({})
	graph["optical"]["state"] = "EVIDENCE RECORDED"
	var blocked := Dependencies.resolve("optical",graph)
	check(blocked["rows"][-1]["state"] == "BLOCKED BY PREREQUISITES", "recorded node cannot bypass missing dependency")
	var split_evidence := {"campaign_research":[
		{"lot":"A","provenance":"physical intake receipt","intact_mass_kg":0.42,"optical_observation":"proxy"},
		{"lot":"B","provenance":"physical intake receipt","intact_mass_kg":0.31,"no_fracture_at_n":250.0},
		{"lot":"bench","provenance":"developer bench (authored specimen)","intact_mass_kg":1.0,"optical_observation":"proxy","fracture_at_n":750.0}]}
	var split_graph := Dependencies.catalog(split_evidence)
	check(split_graph["optical"]["state"] == "EVIDENCE RECORDED" and split_graph["mechanical"]["state"] == "MISSING EVIDENCE", "cannot pool separate or diagnostic lots")
	var resolved := Dependencies.for_project("battery",split_evidence)
	var seen := {}
	for row in resolved["rows"]:
		seen[row["id"]] = true
	check(seen.size() == resolved["total"], "shared prerequisites counted once")
	var empty_lot := {"campaign_research":[{"lot":"spent","provenance":"physical intake receipt","intact_mass_kg":0.0,"fragment_mass_kg":0.0,"optical_observation":"proxy","fracture_at_n":750.0}]}
	check(Dependencies.catalog(empty_lot)["sample"]["state"] == "MISSING EVIDENCE", "consumed inventory cannot qualify current candidate")

	check(eye.sim.save_json() == before, "selection does not change native state")
	check(not t.power_button.visible, "battery cannot execute optical test")
	t.inspect_index(index_for(t,"propulsion"))
	check(t.detail.text.contains("RESEARCH REQUIRED"), "absent drive requires research")
	t.refresh()
	check(t.inspected_id == "propulsion" and t.chosen_id == "battery", "refresh preserves independent selection")
	t.inspect_index(index_for(t,"optics"))
	check(t.power_button.visible and not t.power_button.disabled, "optical test available")
	t.power_button.pressed.emit()
	check(eye.eye_online and eye.sim.get_power_allocations()[0] == 50.0, "button uses native power route")
	check(t.chosen_id == "battery", "power test does not override chosen project")
	check(t.entries[0]["id"] == "arm", "recommendation adapts after seeing")
	check(t.power_button.disabled, "already active optical test not advertised")
	var tab := InputEventKey.new()
	tab.keycode = KEY_TAB
	tab.pressed = true
	t._input(tab)
	check(not t.menu.visible and eye.image.visible, "Tab closes terminal and shows actual camera")
	t.toggle()
	check(t.menu.visible and t.chosen_id == "battery", "reopen preserves plan")
	eye.route_optical_power(false)
	t.refresh()
	check(not eye.eye_online and t.entries[0]["id"] == "optics", "power loss restores optical priority")
	check(t.chosen_id == "battery", "player choice survives changed recommendation")
	var observed: Dictionary = t.snapshot()
	observed["eye_online"] = true
	observed["energy_delta_j"] = -10.0
	var ranked := Planner.recommend(observed)
	check(ranked[0]["id"] == "solar" and ranked[1]["id"] == "battery", "observed deficit prioritizes generation and storage")
	var installed_snapshot := observed.duplicate(true)
	installed_snapshot["experimental_cells"] = [{"module_installed":true,"module_manufactured":true,"module_capacity_j":54600.0}]
	var installed_projects := Planner.recommend(installed_snapshot)
	var installed_battery: Dictionary = {}
	for entry in installed_projects:
		if entry["id"] == "battery":
			installed_battery = entry
	check(installed_battery.get("state") == "PROTOTYPE INSTALLED" and installed_battery.get("score") == 20, "installed prototype changes engineering advice")
	check(Dependencies.catalog(installed_snapshot)["prototype_battery"]["state"] == "EVIDENCE RECORDED", "installed capacity evidence is distinct from production qualification")
	var unknown := Planner.recommend({})
	check(unknown[0]["state"] == "DIAGNOSE", "unknown telemetry does not grant action")
	check(t.number_text(null, 1.0, "W") == "unknown", "missing data distinguished from zero")
	check(t.telemetry.text.contains("unverified"), "fixture limitations visible")
	t.refresh(true)
	check(eye.sim.allocate_power(0, 100.0), "native higher load accepted")
	eye.step(0.25)
	t.refresh(true)
	check(t.observed_delta < 0.0, "measured battery decline comes from native ticks")
	var measured_delta: float = t.observed_delta
	t.refresh()
	check(t.observed_delta == measured_delta, "UI refresh does not erase sampled trend")
	var native_before: String = eye.sim.save_json()
	for module in ["Power", "Materials", "Diagnostics", "Knowledge"]:
		t.show_module(module)
		check(t.active_module == module and (t.data_scroll.visible or t.material_browser.visible or t.rock_book.visible or t.health.visible) and not t.engineering_body.visible, "module switches to " + module)
		check(not t.data_label.text.is_empty(), "module has data: " + module)
		check(t.chosen_id == "battery", "module switch retains chosen project")
	t.show_module("Power")
	check(t.data_label.text.contains("Stored battery energy: " + t.number_text(eye.sim.get_stored_energy_j(), 0.001, "kJ")), "power reads native stored energy")
	check(t.data_label.text.contains("Sensors: 100.00 W"), "power reads actual native allocation")
	t.show_module("Materials")
	check(t.data_label.text.contains("Storage capacity: " + t.number_text(eye.sim.get_storage_capacity_kg(), 1.0, "kg")), "capacity reads native storage")
	# D15: material catalog lists recovered physical lots by actual status.
	var catalog_sample: String=t.module_text("Materials",{"campaign_research":[
		{"lot":"awakening-lot-02","provenance":"physical intake receipt","electrical_stage_count":3,"electrical_kind":"conductor","electrical_qc_pass":true,"electrical_available_kg":0.0},
		{"lot":"awakening-lot-11","provenance":"physical intake receipt","refined_lot":"refined:awakening-lot-11","refined_available_kg":0.0996},
		{"lot":"synthetic-bench-01","provenance":"research bench fixture"},
	]})
	check(catalog_sample.contains("RECOVERED MATERIAL CATALOG | 2 specimen(s)"),"catalog counts only physically recovered lots, not bench fixtures")
	check(catalog_sample.contains("awakening-lot-02 | physical intake receipt | electrical QC passed"),"catalog shows committed-and-qualified lot status")
	check(catalog_sample.contains("awakening-lot-11 | physical intake receipt | 99.600 g refined feed on hand"),"catalog shows mass actually on hand, not original mass")
	check(not catalog_sample.contains("synthetic-bench-01"),"catalog never lists non-physical records")
	var catalog_other_states: String=t.module_text("Materials",{"campaign_research":[
		{"lot":"awakening-lot-04","provenance":"physical intake receipt","intact_mass_kg":0.25},
		{"lot":"awakening-lot-03","provenance":"physical intake receipt","phase_melted":false},
		{"lot":"awakening-lot-01","provenance":"physical intake receipt","intact_mass_kg":0.0},
	]})
	check(catalog_other_states.contains("awakening-lot-04 | physical intake receipt | 0.250 kg intact, not yet processed"),"catalog shows unprocessed intact mass")
	check(catalog_other_states.contains("awakening-lot-03 | physical intake receipt | did not melt under the available phase test"),"catalog shows a negative bounded result, not silence")
	check(catalog_other_states.contains("awakening-lot-01 | physical intake receipt | no original mass on hand; see descendants"),"catalog never resurrects a consumed original lot")
	check(t.material_filter_row.is_visible_in_tree() and t.material_filter.item_count==t.MaterialCatalog.FILTER_KEYS.size(),"Materials shows a usable evidence filter")
	t.material_filter.select(1)
	t.material_filter.item_selected.emit(1)
	check(t.material_filter_key=="electrical" and t.data_label.text.contains("Showing"),"electrical filter updates actual Materials text")
	t.material_filter.select(0)
	t.material_filter.item_selected.emit(0)
	check(t.material_filter_key=="all","all receipts can be restored after filtering")
	t.show_module("Diagnostics")
	check(not t.material_filter_row.is_visible_in_tree(),"material filter is not shown on other modules")
	check(t.data_label.text.contains("CPU integrity: " + t.number_text(eye.sim.get_integrity()["computation"], 100.0, "%")), "diagnostics reads actual integrity")
	check(t.data_label.text.contains("Propulsion hardware: absent"), "legacy drive cannot imply installed propulsion")
	t.show_module("Knowledge")
	check(t.data_label.text.contains("Environmental composition: unknown"), "knowledge does not invent findings")
	check(t.module_text("Power", {}).contains("Circuit allocations: unknown"), "unavailable power is unknown")
	check(t.module_text("Materials", {}).contains("Storage capacity: unknown"), "unavailable storage is unknown")
	t.show_module("Engineering")
	check(t.engineering_body.visible and not t.data_scroll.visible and t.chosen_id == "battery", "engineering restores selection")
	check(eye.sim.save_json() == native_before, "module navigation does not mutate simulation")
	eye.queue_free()
	print("ENGINEERING_TERMINAL_", "PASS" if failures == 0 else "FAIL", " checks=", checks)
	finish_playtest(0 if failures == 0 else 1)
