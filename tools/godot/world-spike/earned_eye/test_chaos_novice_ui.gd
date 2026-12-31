extends SceneTree
## Real GuidanceCard presentation, synthetic guide text only; no scene or save.
const Card := preload("res://earned_eye/guidance_card.gd")
const Novice := preload("res://earned_eye/chaos_novice_observer.gd")
var failures := 0
var checks := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, name: String) -> void:
	checks+=1
	print("CHAOS_NOVICE_UI ", "PASS " if ok else "FAIL ", name)
	if not ok:
		failures+=1

func run() -> void:
	root.size=Vector2i(1280,720)
	var card=Card.new()
	root.add_child(card)
	card.source.text="GOAL: Learn parts\nNEED: Drill bit\nWHERE: Recovery → western rock\nBLOCKED: Need rock stock\nNEXT (2/3): Recovery → Acquire local specimen"
	card.button.text="Collect"
	card.present()
	await process_frame
	var observed:=Novice.capture(card,card.source.text)
	check(observed.routes==["Recovery → Acquire local specimen"],"read visible multi-segment NEXT only")
	check(observed.routes==observed.source_routes and not card.source.is_visible_in_tree(),"hidden source is corroboration only")
	check(observed.button.visible and not observed.button.disabled and observed.button.text=="Collect","named enabled control")
	check({"topic":"Where","text":"Recovery → western rock"} in observed.context and
		{"topic":"Need","text":"Drill bit"} in observed.context and
		{"topic":"Blocked","text":"Need rock stock"} in observed.context,"visible need, location and blocker captured")
	card.button.disabled=true
	card.button.tooltip_text="Fit a drill bit first"
	observed=Novice.capture(card,card.source.text)
	check(observed.button.disabled and observed.button.hint=="Fit a drill bit first","disabled control and refusal retained")
	card.hide()
	observed=Novice.capture(card,card.source.text)
	check(not observed.visible and observed.routes.is_empty() and not observed.button.visible,"hidden card not mistaken for visible advice")
	card.show()
	card.source.text="NEXT: Scan\nNEXT: Collect"
	card.present()
	observed=Novice.capture(card,card.source.text)
	check(observed.routes==["Scan","Collect"],"two competing actions recorded")
	var path_label: Label=card.stack.get_child(0).get_child(0).get_child(0)
	path_label.text="Injected stale action"
	observed=Novice.capture(card,card.source.text)
	check(observed.routes[0]=="Injected stale action" and observed.source_routes[0]=="Scan","actual shown path wins over source")
	card.source.text="NEED: A missing component"
	card.present()
	observed=Novice.capture(card,card.source.text)
	check(observed.routes.is_empty() and observed.source_routes.is_empty(),"no NEXT is not a valid path")
	card.queue_free()
	await process_frame
	print("CHAOS_NOVICE_UI_", "PASS" if failures==0 else "FAIL", " checks=", checks)
	quit(0 if failures==0 else 1)
