extends RefCounted
## OPS-01: read-only projection of current local-orbit native getters.
## Slot keys identify existing bounded native arrays, not new global saved IDs.
## Do not read get_family(): it includes knowledge not yet delivered to the player.
const NAMES := {"ahead":"Snow heap", "low":"Bare stone", "high":"Great rock", "steep":"Iron splinter"}
const BUILDS := {"digger":"digger", "survey":"survey probe", "freighter":"freighter", "engine":"main engine", "factory":"factory hall", "silo":"store room", "ear":"listening dish",
	"center":"control center", "foundry":"foundry", "laboratory":"laboratory", "hangar":"hangar", "observatory":"observatory", "receiver":"sun station", "seed":"seed for the sun"}
const DIG := {"both":"Ice and iron", "ice":"Ice first", "iron":"Iron first"}

static func _read(sim: Object, method: String) -> Dictionary:
	if not is_instance_valid(sim) or not sim.has_method(method):
		return {}
	var value: Variant = sim.call(method)
	return value if value is Dictionary else {}

static func capture(sim: Object) -> Dictionary:
	var departure := _read(sim, "get_departure")
	if not departure.get("in_orbit", false):
		return {}
	# All calls are synchronous reads at the current simulation tick.
	return project({
		"departure":departure, "flight":_read(sim, "get_flight"), "dock":_read(sim, "get_dock"),
		"works":_read(sim, "get_works"), "hauler":_read(sim, "get_hauler"),
		"voyage":_read(sim, "get_voyage"), "legacy":_read(sim, "get_legacy"),
		"tick":sim.call("get_tick") if sim.has_method("get_tick") else null
	})

static func _number(data: Dictionary, key: String) -> bool:
	return data.has(key) and (data[key] is float or data[key] is int)

static func _quantity(data: Dictionary, key: String, units: String) -> String:
	return "%.1f %s" % [float(data[key]), units] if _number(data, key) else "Not reported"

static func _capacity(data: Dictionary, amount: String, maximum: String) -> String:
	return "%s / %s" % [_quantity(data, amount, "kg"), _quantity(data, maximum, "kg")]

static func _percent(data: Dictionary, key: String) -> String:
	return "%.0f%%" % (100.0 * clampf(float(data[key]), 0.0, 1.0)) if _number(data, key) else "Not reported"

static func _remaining(data: Dictionary, key: String) -> String:
	return "%.0f s" % maxf(0.0, float(data[key])) if _number(data, key) else "Not reported"

static func _place(bodies: Array, index: int) -> String:
	if index == -1:
		return "Dock region"
	if index < 0 or index >= bodies.size():
		return "Location not reported"
	var b: Dictionary = bodies[index]
	# Native exposes target IDs before observation, but the player has not earned names.
	if not b.get("seen", false):
		return "Unsurveyed target %d" % (index + 1)
	return String(NAMES.get(String(b.get("id", "")), "Surveyed target %d" % (index + 1)))

static func _asset(id: String, title: String, group: String, state: String, location: String, detail: String, controls: String = "") -> Dictionary:
	return {"id":id, "title":title, "group":group, "state":state, "location":location, "detail":detail, "controls":controls}

static func project(snapshot: Dictionary) -> Dictionary:
	var departure: Dictionary = snapshot.get("departure", {})
	if not departure.get("in_orbit", false):
		return {}
	var flight: Dictionary = snapshot.get("flight", {})
	var dock: Dictionary = snapshot.get("dock", {})
	var works: Dictionary = snapshot.get("works", {})
	var hauler: Dictionary = snapshot.get("hauler", {})
	var voyage: Dictionary = snapshot.get("voyage", {})
	var legacy: Dictionary = snapshot.get("legacy", {})
	var bodies: Array = works.get("bodies", [])
	var rows: Array[Dictionary] = []
	var ship_location := "In orbit"
	var ship_state := "Operational" if not flight.is_empty() else "Unknown"
	var ship_details := "Propellant: " + (_capacity(flight, "gas_kg", "tank_kg") if not flight.is_empty() else _quantity(departure, "gas_on_board_kg", "kg"))
	if voyage.get("under_way", false):
		ship_location = "En route to " + _place(bodies, int(voyage.get("to", -2)))
		ship_state = "Working"
		ship_details += "\nTransit remaining: " + _remaining(voyage, "left_s")
	elif not voyage.is_empty() and not voyage.get("home", true):
		ship_location = _place(bodies, int(voyage.get("at", -2)))
	elif dock.get("beside", false):
		ship_location = "Beside the dock site"
	elif voyage.get("home", false):
		ship_location = "Dock region (not beside station)"
	if voyage.get("stranded", false):
		ship_state = "Attention"
		ship_details += "\nReturn requires relief propellant. Relief remaining: " + _remaining(voyage, "relief_s")
	if _number(voyage, "heavy_aboard_kg"):
		ship_details += "\nHeavy metal aboard: " + _quantity(voyage, "heavy_aboard_kg", "kg")
	rows.append(_asset("probe", "Your spacecraft", "Ship", ship_state, ship_location, ship_details))
	var done := bool(dock.get("done", false))
	var building := float(dock.get("piece_s", 0.0)) > 0.0
	var ordered := bool(dock.get("working", false))
	var blocker := String(dock.get("blocker", ""))
	var pieces := "%d / %d pieces" % [int(dock["pieces"]), int(dock["pieces_all"])] if _number(dock, "pieces") and _number(dock, "pieces_all") else "Construction progress not reported"
	if done or building or int(dock.get("pieces", 0)) > 0:
		var info := pieces
		var state := "Operational" if done else "Working" if building else "Attention" if not blocker.is_empty() else "Operational" if ordered else "Idle"
		if done:
			info += "\nDock gas: " + _capacity(dock, "store_gas_kg", "store_gas_max_kg")
			info += "\nDock iron: " + _capacity(dock, "store_iron_kg", "store_iron_max_kg")
			info += "\nDock heavy metal: " + _quantity(works, "heavy_kg", "kg")
			info += "\nAggregate rock processing: " + _quantity(works, "dig_kgps", "kg/s")
			var make := String(works.get("making", ""))
			if not make.is_empty():
				state = "Working"
				info += "\nManufacturing: %s · %s" % [BUILDS.get(make, make), _percent(works, "make_share")]
			elif works.is_empty():
				info += "\nFactory and worker status not reported."
		elif not building and not blocker.is_empty():
			info += "\nBlocked: " + blocker
		else:
			info += "\nConstruction order: " + ("Active" if ordered else "Paused")
		rows.append(_asset("dock", "Orbital dock", "Station", state, "Dock site", info, "works" if done and not works.is_empty() else "builder" if not done else ""))
	if dock.get("builder", false) or float(dock.get("print_share", 0.0)) > 0.0 or building:
		var ready := bool(dock.get("builder", false))
		var state := "Attention" if not blocker.is_empty() and not building else "Working" if building else "Operational" if ordered or not ready else "Idle"
		var info := "Dock construction: " + pieces if ready else "Builder fabrication: " + _percent(dock, "print_share")
		if done:
			state = "Idle"
			info += "\nDock complete; no further builder task reported."
		elif state == "Attention":
			info += "\nBlocked: " + blocker
		rows.append(_asset("builder", "Builder", "Worker", state, "Dock site / workshop", info, "" if done else "builder"))
	if not hauler.is_empty():
		var state := String(hauler.get("state", ""))
		var label: String = {"docked":"In the stern bay", "down":"Outbound", "up":"Returning", "wait":"Waiting"}.get(state, state.capitalize() if not state.is_empty() else "State not reported")
		var detail := "State: %s\nTank: %s\nCargo: %s" % [label, _capacity(hauler, "gas_kg", "tank_kg"), _capacity(hauler, "hold_kg", "hold_max_kg")]
		detail += "\nStanding order: " + (String(hauler.get("cargo", "Not reported")) if hauler.get("ordered", false) else "None") + "\nTrips: " + (str(hauler["trips"]) if _number(hauler, "trips") else "Not reported")
		rows.append(_asset("hauler", "Hauler", "Worker", "Working" if hauler.get("ordered", false) else "Idle", "Ship / assigned route" if state != "docked" else "Stern bay", detail, "hauler"))
	var factory: Dictionary = works.get("factory", {})
	if factory.get("built", false):
		var wait := String(factory.get("waits_for", ""))
		var working := bool(factory.get("working", false))
		var need := String(factory.get("missing", ""))
		var state := "Idle" if not working else "Attention" if not wait.is_empty() else "Working" if not String(works.get("making", "")).is_empty() else "Operational"
		var info := "Next demand: " + String(BUILDS.get(need, need)) if working and not need.is_empty() else "No missing item reported" if working else "Factory paused"
		if working and not wait.is_empty():
			info += "\nBlocked: " + wait
		if _number(factory, "silos_built"):
			info += "\nStore rooms built: " + str(factory["silos_built"])
		rows.append(_asset("factory", "Factory hall", "Station", state, "Dock site", info, "works"))
	for i in range(works.get("fleet", []).size()):
		var worker: Dictionary = works["fleet"][i]
		var seam := String(worker.get("seam", ""))
		var info := "Dock mining order: " + String(DIG.get(String(works.get("order", "")), "Not reported"))
		info += "\nGround: " + (seam.capitalize() if not seam.is_empty() else "No identified seam")
		info += "\nIndividual extraction rate not reported."
		rows.append(_asset("digger:%d" % i, "Digger %d" % (i + 1), "Worker", "Operational", "Dock rock", info, "works"))
	for i in range(works.get("probes", []).size()):
		var worker: Dictionary = works["probes"][i]
		var target := int(worker.get("to", -2))
		var at := int(worker.get("at", -2))
		var travelling := target >= 0
		var name := _place(bodies, target if travelling else at)
		var detail := "Survey order: " + ("Active" if works.get("surveying", false) else "Paused")
		if travelling:
			detail += "\nTravel remaining: " + _remaining(worker, "left_s")
		else:
			detail += "\nLast reported place: " + name
			if works.get("all_seen", false):
				detail += "\nAll targets reported."
		rows.append(_asset("survey:%d" % i, "Survey probe %d" % (i + 1), "Worker", "Working" if travelling else "Operational" if works.get("surveying", false) and not works.get("all_seen", false) else "Idle", "En route to " + name if travelling else name, detail, "works"))
	for i in range(works.get("freighters", []).size()):
		var worker: Dictionary = works["freighters"][i]
		var leg := String(worker.get("leg", ""))
		var bound := int(worker.get("bound", -2))
		var body := int(worker.get("body", -2))
		var location := "Location not reported"
		var state := "Unknown"
		var detail := "Standing route: " + ("Rest at dock" if bound == -1 else _place(bodies, bound))
		if leg == "home":
			location = "Dock site"
			state = "Idle" if bound == -1 else "Operational"
			# Native freight_step_v1 waits at home until the dock has the trip fuel.
			if bound >= 0 and _number(dock, "store_gas_kg") and _number(works, "fuel_kg") and float(dock["store_gas_kg"]) + 1e-9 < float(works["fuel_kg"]):
				state = "Attention"
				detail += "\nWaiting for dock propellant: %s / %s" % [_quantity(dock, "store_gas_kg", "kg"), _quantity(works, "fuel_kg", "kg")]
		elif leg in ["out", "dig", "back"]:
			state = "Working"
			location = {"out":"En route to ", "dig":"Gathering at ", "back":"Returning from "}[leg] + _place(bodies, body)
			detail += "\nHome in: " + _remaining(worker, "home_in_s")
		detail += "\nCargo amount not reported."
		var asset := _asset("freighter:%d" % i, "Freighter %d" % (i + 1), "Worker", state, location, detail, "works")
		asset["bound"] = bound
		asset["command_blocker"] = "Pause the factory before changing freight orders." if factory.get("working", false) else ""
		var destinations: Array[Dictionary] = []
		for j in range(bodies.size()):
			if bodies[j].get("seen", false):
				destinations.append({"id":j, "label":_place(bodies, j)})
		asset["destinations"] = destinations
		rows.append(asset)
	if not legacy.is_empty():
		rows.append(_asset("other-body", "Unoccupied body", "Ship", "Working" if legacy.get("digs", false) else "Idle", "Dock region", "Gas aboard: " + _quantity(legacy, "gas_kg", "kg") + "\n" + ("Gathers for the dock" if legacy.get("digs", false) else "Resting"), "legacy"))
	var overview := "No completed dock reported."
	if done:
		overview = "Dock stores: %s gas · %s iron · %s heavy metal" % [_quantity(dock, "store_gas_kg", "kg"), _quantity(dock, "store_iron_kg", "kg"), _quantity(works, "heavy_kg", "kg")]
	elif not dock.is_empty():
		overview = "Dock construction: " + pieces
		if not building and not blocker.is_empty():
			overview += "\nNext blocker: " + blocker
	var production: Array[Dictionary] = []
	if factory.get("built", false):
		for spec in [["digger","diggers","Diggers",3],["survey","probes","Survey probes",2],["silo","silos","Storage rooms",4]]:
			if factory.has(spec[1]):
				production.append({"kind":spec[0],"body":-1,"label":spec[2],"max":spec[3],"count":int(factory[spec[1]])})
		var routes: Array = factory.get("routes", [])
		for i in range(mini(routes.size(), bodies.size())):
			if bodies[i].get("seen", false):
				production.append({"kind":"freighter","body":i,"label":"Freighters to " + _place(bodies,i),"max":int(works.get("freighters_most", 8)),"count":int(routes[i])})
	return {"production":production,"assets":rows, "overview":overview, "tick":snapshot.get("tick"), "survey_available":not works.get("probes", []).is_empty() and works.has("surveying"), "surveying":bool(works.get("surveying", false)), "survey_complete":bool(works.get("all_seen", false)), "mining_available":done and String(works.get("order", "")) in DIG, "mining_priority":String(works.get("order", "")), "factory_available":bool(factory.get("built", false)) and factory.has("working"), "factory_working":bool(factory.get("working", false))}
