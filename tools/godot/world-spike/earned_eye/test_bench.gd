extends Node3D
## The fixture as it stood for one finished test: a different picture for each
## kind, with the reading it gave. A schematic drawn from the recorded report,
## like the rest of Observe. It shows no property that was not measured.
const DIAL_START := 120.0
const DIAL_SWEEP := 240.0
## Which picture each test in lab_reports.gd gets.
const PICTURES := {
	"inspect": "lamp", "electrical": "clips", "electrical qualification": "clips", "electrical QC": "clips", "bias": "scope",
	"thermal": "heat", "phase cycle": "heat", "outgas": "dome", "crush": "press", "electrical forming": "press", "collector forming": "press",
	"photovoltaic screening": "sun", "collector load QC": "sun", "actuator force test": "pull", "tap": "hammer", "drop": "drop",
	"reaction": "balance", "metrology": "calipers", "XRF (X-ray fluorescence spectroscopy)": "xray", "XRF reference check": "xray",
	"fragment classification": "sieve", "refinement": "parted", "manufacturing": "mold"}
## These tests are done on a formed plate and not on the rough rock.
const PLATES := ["electrical qualification", "electrical QC", "electrical forming", "collector forming", "photovoltaic screening", "collector load QC", "actuator force test"]

var rigs: Dictionary = {}
var rock: MeshInstance3D
var plate: MeshInstance3D
var shards: Node3D
var dial: Node3D
var needle: Node3D
var readout: Node3D
var reading: Label3D
var trace: Node3D
var bars: Array[MeshInstance3D] = []
var spot: MeshInstance3D
var ram: Node3D
var steel: StandardMaterial3D
var dark: StandardMaterial3D
var copper: StandardMaterial3D
var pale: StandardMaterial3D
var red: StandardMaterial3D
var teal: StandardMaterial3D
var stone: StandardMaterial3D

func paint(color: Color, metallic: float = 0.0, roughness: float = 0.75) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metallic
	m.roughness = roughness
	return m

func light(color: Color) -> StandardMaterial3D:
	var m := paint(color)
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m

func part(parent: Node, mesh: Mesh, at: Vector3, mat: Material, turn := Vector3.ZERO) -> MeshInstance3D:
	var item := MeshInstance3D.new()
	item.mesh = mesh
	item.material_override = mat
	parent.add_child(item)
	item.position = at
	item.rotation_degrees = turn
	return item

func box(parent: Node, at: Vector3, size: Vector3, mat: Material, turn := Vector3.ZERO) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return part(parent, mesh, at, mat, turn)

func rod(parent: Node, at: Vector3, radius: float, height: float, mat: Material, turn := Vector3.ZERO, top := -1.0) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius if top < 0.0 else top
	mesh.bottom_radius = radius
	mesh.height = height
	return part(parent, mesh, at, mat, turn)

func ball(parent: Node, at: Vector3, radius: float, mat: Material, segments := 24, rings := 12) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 1.85
	mesh.radial_segments = segments
	mesh.rings = rings
	return part(parent, mesh, at, mat)

func rig(id: String) -> Node3D:
	var node := Node3D.new()
	add_child(node)
	node.hide()
	rigs[id] = node
	return node

func mount() -> void:
	steel = paint(Color(0.42, 0.45, 0.47), 0.55, 0.42)
	dark = paint(Color(0.10, 0.12, 0.13), 0.1, 0.7)
	copper = paint(Color(0.62, 0.36, 0.20), 0.45, 0.45)
	pale = paint(Color(0.86, 0.87, 0.84), 0.0, 0.7)
	red = paint(Color(0.80, 0.22, 0.12), 0.0, 0.6)
	teal = paint(Color(0.20, 0.76, 0.78), 0.0, 0.6)
	stone = paint(Color(0.55, 0.55, 0.55), 0.0, 0.88)
	box(self, Vector3(0, -0.06, -0.05), Vector3(2.4, 0.12, 1.5), steel)
	rock = ball(self, Vector3(0, 0.36, 0), 0.4, stone, 8, 5)
	rock.rotation_degrees = Vector3(13, 21, 9)
	plate = box(self, Vector3(0, 0.12, 0), Vector3(0.9, 0.12, 0.6), paint(Color(0.66, 0.62, 0.55), 0.5, 0.45))
	shards = Node3D.new()
	add_child(shards)
	for i in 9:
		var turn := i * 2.4
		ball(shards, Vector3(cos(turn), 0.0, sin(turn)) * (0.13 + 0.045 * i) + Vector3(0, 0.09, 0), 0.10 + 0.02 * (i % 3), stone, 5, 3).rotation_degrees = Vector3(i * 40, i * 77, 0)
	dial = Node3D.new()
	add_child(dial)
	dial.position = Vector3(-0.95, 1.08, -0.6)
	rod(dial, Vector3.ZERO, 0.34, 0.05, pale, Vector3(90, 0, 0))
	rod(dial, Vector3(0, -0.70, -0.04), 0.04, 0.95, steel)
	for i in 11:
		var tick := Node3D.new()
		dial.add_child(tick)
		tick.rotation_degrees.z = DIAL_START - DIAL_SWEEP * i / 10.0
		box(tick, Vector3(0, 0.28, 0.035), Vector3(0.018 if i % 5 else 0.032, 0.07, 0.01), dark)
	needle = Node3D.new()
	dial.add_child(needle)
	box(needle, Vector3(0, 0.11, 0.05), Vector3(0.026, 0.26, 0.012), red)
	readout = Node3D.new()
	add_child(readout)
	readout.position = Vector3(0.62, 1.42, -0.62)
	box(readout, Vector3.ZERO, Vector3(1.5, 0.40, 0.06), dark)
	box(readout, Vector3(0.5, -0.80, -0.02), Vector3(0.07, 1.25, 0.05), steel)
	reading = Label3D.new()
	reading.font_size = 64
	reading.pixel_size = 0.0036
	reading.modulate = Color(0.62, 0.95, 0.80)
	reading.position.z = 0.04
	reading.no_depth_test = false
	readout.add_child(reading)
	_build_rigs()

func _build_rigs() -> void:
	# A lamp and the optical head look at the rock.
	var r := rig("lamp")
	rod(r, Vector3(-0.9, 0.95, 0.3), 0.22, 0.3, dark, Vector3(0, 0, 50), 0.10)
	rod(r, Vector3(-0.76, 0.84, 0.3), 0.2, 0.03, light(Color(1.0, 0.95, 0.78)), Vector3(0, 0, 50))
	rod(r, Vector3(-1.05, 0.45, 0.3), 0.04, 0.95, steel)
	box(r, Vector3(0.95, 0.75, 0.45), Vector3(0.42, 0.30, 0.30), dark, Vector3(0, 25, 18))
	rod(r, Vector3(0.70, 0.66, 0.33), 0.11, 0.20, steel, Vector3(0, -25, 108))
	rod(r, Vector3(1.0, 0.33, 0.45), 0.04, 0.7, steel)
	# Two contacts, wires and a meter.
	r = rig("clips")
	contacts(r)
	# The same contacts, and a screen with the voltage pulse one way and back.
	r = rig("scope")
	contacts(r)
	box(r, Vector3(-0.85, 0.95, -0.6), Vector3(0.95, 0.70, 0.12), dark)
	box(r, Vector3(-0.85, 0.95, -0.53), Vector3(0.84, 0.58, 0.01), paint(Color(0.04, 0.12, 0.10)))
	trace = Node3D.new()
	r.add_child(trace)
	trace.position = Vector3(-0.85, 0.95, -0.515)
	# Copper heater rails and a thermometer.
	r = rig("heat")
	for x in [-0.62, 0.62]:
		box(r, Vector3(x, 0.24, 0), Vector3(0.12, 0.16, 1.25), copper)
	box(r, Vector3(0, 0.24, -0.62), Vector3(1.3, 0.12, 0.1), copper)
	rod(r, Vector3(0.22, 0.72, 0.1), 0.025, 0.62, pale, Vector3(0, 0, -28))
	# A sealed glass dome with its gauge line.
	r = rig("dome")
	var glass := paint(Color(0.70, 0.88, 0.95, 0.20), 0.0, 0.1)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ball(r, Vector3(0, 0.40, 0), 0.68, glass)
	rod(r, Vector3(0, 0.03, 0), 0.72, 0.07, steel)
	rod(r, Vector3(-0.68, 0.45, -0.45), 0.03, 0.75, copper, Vector3(0, 0, 55))
	# A press: columns, crosshead and ram.
	r = rig("press")
	for x in [-0.62, 0.62]:
		rod(r, Vector3(x, 0.62, -0.1), 0.06, 1.24, steel)
	box(r, Vector3(0, 1.22, -0.1), Vector3(1.45, 0.16, 0.34), dark)
	ram = Node3D.new()
	r.add_child(ram)
	rod(ram, Vector3(0, 0.44, 0), 0.10, 0.80, steel)
	rod(ram, Vector3.ZERO, 0.36, 0.08, steel)
	# A reference lamp straight above the plate.
	r = rig("sun")
	rod(r, Vector3(0, 1.02, 0), 0.42, 0.26, dark, Vector3.ZERO, 0.20)
	rod(r, Vector3(0, 0.88, 0), 0.38, 0.03, light(Color(1.0, 0.93, 0.68)))
	var beam := light(Color(1.0, 0.93, 0.68, 0.13))
	beam.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rod(r, Vector3(0, 0.52, 0), 0.50, 0.68, beam, Vector3.ZERO, 0.36)
	for x in [-0.3, 0.3]:
		rod(r, Vector3(x, 0.10, 0.45), 0.02, 0.5, copper, Vector3(90, 0, 0))
	# A coil that pulls on a bar.
	r = rig("pull")
	for i in 7:
		rod(r, Vector3(-0.36 + 0.12 * i, 0.32, 0), 0.24, 0.07, copper, Vector3(0, 0, 90))
	rod(r, Vector3(0.75, 0.32, 0), 0.07, 0.8, steel, Vector3(0, 0, 90))
	box(r, Vector3(1.18, 0.32, 0), Vector3(0.08, 0.5, 0.4), dark)
	# A light hammer.
	r = rig("hammer")
	rod(r, Vector3(0.72, 0.88, 0), 0.03, 0.85, pale, Vector3(0, 0, -62))
	rod(r, Vector3(0.36, 0.72, 0), 0.08, 0.26, steel, Vector3(0, 0, 28))
	for i in 3:
		var ring := TorusMesh.new()
		ring.inner_radius = 0.50 + 0.14 * i
		ring.outer_radius = 0.515 + 0.14 * i
		part(r, ring, Vector3(0, 0.34, 0), teal)
	# A measuring post, with the rock at the top of its fall.
	r = rig("drop")
	box(r, Vector3(-0.42, 0.72, -0.2), Vector3(0.10, 1.45, 0.06), pale)
	for i in 11:
		box(r, Vector3(-0.36, 0.05 + 0.135 * i, -0.16), Vector3(0.12 if i % 5 else 0.20, 0.014, 0.02), dark)
	for i in 3:
		box(r, Vector3(0.05, 0.12 + 0.13 * i, 0), Vector3(0.03, 0.07, 0.03), teal)
	# A balance beam with the hot spot under gas.
	r = rig("balance")
	rod(r, Vector3(0, 0.55, -0.35), 0.04, 1.1, steel)
	box(r, Vector3(0, 1.08, -0.35), Vector3(1.5, 0.05, 0.07), steel, Vector3(0, 0, -4))
	for x in [-0.72, 0.72]:
		rod(r, Vector3(x, 0.82, -0.35), 0.01, 0.5, dark)
		rod(r, Vector3(x, 0.57, -0.35), 0.22, 0.03, pale)
	ball(r, Vector3(0.72, 0.66, -0.35), 0.09, stone, 6, 4)
	spot = ball(r, Vector3(0, 0.62, 0.22), 0.07, light(Color(1.0, 0.45, 0.12)), 12, 6)
	rod(r, Vector3(0.45, 0.72, 0.30), 0.035, 0.7, copper, Vector3(0, 0, 75))
	# Jaws on both sides.
	r = rig("calipers")
	box(r, Vector3(0, 0.88, 0), Vector3(1.4, 0.08, 0.08), teal)
	for x in [-0.44, 0.44]:
		box(r, Vector3(x, 0.56, 0), Vector3(0.05, 0.62, 0.10), teal)
	# An X-ray tube, a detector, and the counts by energy.
	r = rig("xray")
	rod(r, Vector3(-0.72, 0.85, 0.2), 0.13, 0.55, dark, Vector3(0, 0, 45))
	rod(r, Vector3(0.72, 0.85, 0.2), 0.11, 0.5, steel, Vector3(0, 0, -45))
	box(r, Vector3(-0.85, 1.42, -0.62), Vector3(1.0, 0.62, 0.05), dark)
	rod(r, Vector3(-0.85, 0.55, -0.64), 0.03, 1.1, steel)
	for i in 8:
		bars.append(box(r, Vector3(-1.23 + 0.11 * i, 1.16, -0.58), Vector3(0.06, 1.0, 0.02), teal))
	# Two trays under a mesh.
	r = rig("sieve")
	for x in [-0.42, 0.42]:
		box(r, Vector3(x, 0.05, 0), Vector3(0.72, 0.08, 0.8), dark)
	for i in 9:
		box(r, Vector3(-0.8 + 0.2 * i, 0.62, 0), Vector3(0.015, 0.02, 0.9), steel)
		box(r, Vector3(0, 0.62, -0.44 + 0.11 * i), Vector3(1.65, 0.02, 0.012), steel)
	for i in 14:
		ball(r, Vector3(-0.42 + 0.09 * (i % 5) - 0.18, 0.13, -0.25 + 0.2 * (i / 5)), 0.035, teal, 5, 3)
	for i in 5:
		ball(r, Vector3(0.25 + 0.17 * (i % 3), 0.19, -0.18 + 0.32 * (i / 3)), 0.10, stone, 5, 3)
	# The two fractions, side by side.
	r = rig("parted")
	rod(r, Vector3(-0.45, 0.14, 0), 0.38, 0.22, steel)
	rod(r, Vector3(-0.45, 0.26, 0), 0.32, 0.03, copper)
	rod(r, Vector3(0.55, 0.12, 0), 0.26, 0.18, steel)
	ball(r, Vector3(0.55, 0.22, 0), 0.18, dark, 6, 3)
	# An open mold and the blank that came out of it.
	r = rig("mold")
	box(r, Vector3(-0.55, 0.12, 0), Vector3(0.85, 0.2, 0.8), dark)
	box(r, Vector3(-0.55, 0.215, 0), Vector3(0.62, 0.03, 0.56), steel)
	box(r, Vector3(0.55, 0.13, 0), Vector3(0.6, 0.22, 0.54), stone)

func contacts(parent: Node3D) -> void:
	for side in [-1, 1]:
		rod(parent, Vector3(side * 0.56, 0.36, 0.05), 0.05, 0.36, copper, Vector3(0, 0, side * 72), 0.02)
		box(parent, Vector3(side * 0.80, 0.42, 0.05), Vector3(0.22, 0.16, 0.16), red if side > 0 else dark)
		rod(parent, Vector3(side * 0.90, 0.72, -0.25), 0.018, 0.85, red if side > 0 else dark, Vector3(-40, 0, 0))

func has_picture(test: String) -> bool:
	return PICTURES.has(test)

## What the instrument said, short enough for its screen, and how far round the
## dial that is (below 0: this instrument has no dial).
static func answer(test: String, record: Dictionary, row: Dictionary) -> Dictionary:
	var number := func(value: Variant) -> float: return float(value) if value is float or value is int else 0.0
	match test:
		"electrical", "electrical qualification", "electrical QC":
			var ohm: float = number.call(row.get("resistance_ohm") if test == "electrical" else record.get("electrical_qc_ohm" if test == "electrical QC" else "refined_resistance_ohm"))
			return {"text": ohms(ohm), "at": clampf((log(maxf(ohm, 1e-3)) / log(10.0) + 3.0) / 12.0, 0.0, 1.0)}
		"thermal":
			var rise: float = number.call(row.get("temperature_rise_k"))
			return {"text": "+%.2f K" % rise, "at": clampf(rise / 10.0, 0.0, 1.0)}
		"phase cycle":
			var peak: float = number.call(row.get("peak_temperature_k"))
			return {"text": "%.0f K, %s" % [peak, "melted" if record.get("phase_melted", false) else "solid"], "at": clampf((peak - 273.0) / 400.0, 0.0, 1.0)}
		"crush":
			var force: float = number.call(row.get("force_n"))
			return {"text": "%.0f N, %s" % [force, "broke" if row.get("outcome", "") == "fractured" else "held"], "at": clampf(force / 1500.0, 0.0, 1.0)}
		"outgas":
			var share: float = number.call(record.get("volatile_fraction"))
			return {"text": "%.1f %% gas" % (100.0 * share), "at": clampf(share / 0.1, 0.0, 1.0)}
		"bias":
			return {"text": "%.1f mV left" % number.call(record.get("bias_pulse_relaxation_mv")), "at": -1.0}
		"photovoltaic screening", "collector load QC":
			return {"text": "%.2f V" % number.call(record.get("pv_loaded_voltage_v" if test == "photovoltaic screening" else "collector_qc_voltage_v")), "at": -1.0}
		"actuator force test":
			var pull: float = number.call(record.get("drive_force_proxy_n"))
			return {"text": "%.0f N pull" % pull, "at": clampf(pull / 500.0, 0.0, 1.0)}
		"tap":
			return {"text": "%.0f Hz, Q %.0f" % [number.call(record.get("tap_frequency_hz")), number.call(record.get("tap_quality"))], "at": -1.0}
		"drop":
			return {"text": "%.3f m/s²" % number.call(record.get("gravity_mps2")), "at": -1.0}
		"reaction":
			var gain: float = number.call(record.get("reaction_gain_mg"))
			return {"text": "+%.0f mg/g" % gain if gain > 0.0 else "no reaction", "at": -1.0}
		"metrology":
			var density: float = number.call(record.get("density_proxy_kg_m3"))
			return {"text": "%.0f kg/m³" % density if density > 0.0 else "installed", "at": -1.0}
		"refinement":
			return {"text": "%.1f %% pure" % (100.0 * number.call(record.get("refined_purity"))), "at": -1.0}
		"fragment classification":
			return {"text": "%.0f g + %.0f g" % [1000.0 * number.call(record.get("fragment_fine_kg")), 1000.0 * number.call(record.get("fragment_coarse_kg"))], "at": -1.0}
	return {"text": "", "at": -1.0}

static func ohms(value: float) -> String:
	for unit in [[1e9, "G"], [1e6, "M"], [1e3, "k"]]:
		if value >= unit[0]:
			return "%.1f %sohm" % [value / unit[0], unit[1]]
	return "%.3f ohm" % value if value < 1.0 else "%.0f ohm" % value

func show_test(test: String, record: Dictionary, row: Dictionary) -> void:
	var picture := String(PICTURES.get(test, ""))
	for id in rigs:
		rigs[id].visible = id == picture
	var broke: bool = test == "crush" and row.get("outcome", "") == "fractured"
	var flat: bool = test in PLATES
	plate.visible = flat and picture != "pull"
	shards.visible = broke
	rock.visible = not flat and not broke and not picture in ["sieve", "parted", "mold"]
	rock.position.y = 1.05 if picture == "drop" else 0.36
	rock.scale = Vector3.ONE * (0.75 if picture == "drop" else 1.0)
	var said := answer(test, record, row)
	dial.visible = float(said["at"]) >= 0.0
	dial.position.x = -1.12 if picture == "press" else -0.95
	ram.position.y = 0.34 if broke else 0.22 if flat else 0.74
	needle.rotation_degrees.z = DIAL_START - DIAL_SWEEP * maxf(float(said["at"]), 0.0)
	readout.visible = not String(said["text"]).is_empty()
	reading.text = said["text"]
	if picture == "scope":
		draw_trace(record)
	elif picture == "xray":
		draw_counts(record.get("xrf_channels", []))
	elif picture == "balance":
		spot.scale = Vector3.ONE * (1.5 if float(record.get("reaction_gain_mg", 0.0)) > 0.0 else 1.0)

## The recorded currents one way and reversed, then what stayed behind.
func draw_trace(record: Dictionary) -> void:
	for old in trace.get_children():
		trace.remove_child(old)
		old.free()
	var up := absf(float(record.get("bias_pulse_positive_microamp", 0.0)))
	var down := absf(float(record.get("bias_pulse_negative_microamp", 0.0)))
	var most := maxf(maxf(up, down), 1e-9)
	var left := clampf(float(record.get("bias_pulse_relaxation_mv", 0.0)) / 30.0, 0.0, 1.0)
	var last := Vector2(-0.38, 0.0)
	for i in range(1, 41):
		var t := i / 40.0
		var y := 0.0
		if t > 0.12 and t <= 0.42:
			y = 0.24 * up / most
		elif t > 0.42 and t <= 0.72:
			y = -0.24 * down / most
		elif t > 0.72:
			y = -0.24 * left * exp(-(t - 0.72) * 9.0)
		var next := Vector2(-0.38 + 0.76 * t, y)
		var run := next - last
		box(trace, Vector3((last.x + next.x) * 0.5, (last.y + next.y) * 0.5, 0), Vector3(run.length() + 0.008, 0.014, 0.004), teal, Vector3(0, 0, rad_to_deg(run.angle())))
		last = next

func draw_counts(channels: Array) -> void:
	var most := 1.0
	for channel in channels:
		most = maxf(most, float(channel.get("counts", 0.0)))
	for i in bars.size():
		var share: float = float(channels[i].get("counts", 0.0)) / most if i < channels.size() else 0.0
		bars[i].visible = share > 0.0
		bars[i].scale.y = maxf(0.02, 0.5 * share)
		bars[i].position.y = 1.16 + 0.5 * bars[i].scale.y
