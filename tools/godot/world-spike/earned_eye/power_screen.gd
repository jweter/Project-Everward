extends VBoxContainer
## The Power screen: where power comes from, where it goes, what the next two
## days of light bring at this load, and sleeping until there is enough of it.
## Every figure is the simulation's own; the forecast repeats its light cycle.
const Look = preload("res://earned_eye/interface_theme.gd")
const Plain = preload("res://earned_eye/plain_words.gd")
const Icons = preload("res://earned_eye/icons.gd")
const BAR_ROW := 34.0
const SIGNS := {"Surviving solar fragment": "solar", "Other collectors": "solar", "Refolded fan": "solar", "Fans of the stern": "solar", "Computer": "computer", "Optics": "lens", "Thermal": "heat", "Propulsion": "propulsion", "Together": "net", "Running now": "clock"}

const DAY_S := 600.0
const AHEAD_S := 1200.0
const STEP_S := 10.0
const FRAGMENT_PEAK_W := 50.0
## Enough light to survey and read by, as the simulation asks (kSurveyMinIrradiance).
const DAYLIGHT := 150.0
const SLEEP_STEP_TICKS := 20_000_000
const SLEEP_LIMIT := 600
const NEARLY_FULL := 0.98
const CIRCUITS := [[2, "Computer", 25.0, "Thinking, planning and every lab step"], [0, "Optics", 50.0, "The eye, the camera feed and looking at specimens"],
	[3, "Thermal", 25.0, "Heating tests, melting and gas capture"], [1, "Propulsion", 0.0, "Hops and flight"]]

var host: Node
var outlook: Label
var sources: GridContainer
var loads: GridContainer
var chart: Control
var from_bars: Control
var to_bars: Control
var to_target: Button
var to_light: Button
var only_cpu: Button
var wake: Button
var note: Label
var power: Dictionary = {}
var course: Array[Dictionary] = []
var shown := ""

func _init(owner_eye: Node) -> void:
	host = owner_eye
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 8)
	outlook = _label("")
	outlook.add_theme_font_size_override("font_size", 16)
	var actions := HFlowContainer.new()
	add_child(actions)
	to_target = _button(actions, "Recharge", sleep_to_target)
	to_light = _button(actions, "Sleep until it is light", sleep_to_light)
	only_cpu = _button(actions, "Keep only the computer on", keep_computer)
	wake = _button(actions, "Turn the circuits back on", wake_up)
	note = _label("")
	note.theme_type_variation = "MutedLabel"
	_heading("The next two days at this load")
	chart = Control.new()
	chart.custom_minimum_size = Vector2(0, 168)
	chart.tooltip_text = "Yellow: solar power. Red line: what your circuits use. Blue: how full the battery will be. One day here is 10 minutes."
	chart.draw.connect(_draw_chart)
	add_child(chart)
	_heading("WHERE POWER COMES FROM")
	sources = _grid(4)
	from_bars = _bars(sources)
	_heading("WHERE IT GOES")
	loads = _grid(4)
	to_bars = _bars(loads)

func _label(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(label)
	return label

func _heading(text: String) -> void:
	_label(Look.calm(text)).theme_type_variation = "HeadingLabel"

func _button(row: Control, text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.pressed.connect(action)
	row.add_child(button)
	return button

func _grid(columns: int) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = columns
	grid.add_theme_constant_override("h_separation", 24)
	add_child(grid)
	return grid

## The rows of a grid as bars on one scale. The grid keeps the words and stays hidden.
func _bars(grid: GridContainer) -> Control:
	grid.hide()
	var bars := Control.new()
	bars.draw.connect(func(): _draw_bars(bars, grid))
	bars.resized.connect(bars.queue_redraw)
	add_child(bars)
	return bars

func _draw_bars(bars: Control, grid: GridContainer) -> void:
	var font := Look.lettering(0.2)
	var words := grid.get_children().map(func(l): return l.text)
	var most := 1.0
	for i in range(grid.columns, words.size(), grid.columns):
		most = maxf(most, maxf(words[i + 1].to_float(), words[i + 2].to_float()))
	var name_w := minf(320.0, bars.size.x*0.30)
	var bar_w := bars.size.x*0.26
	var y := 0.0
	for i in range(grid.columns, words.size(), grid.columns):
		var now: float = words[i + 1].to_float()
		var ink := Look.AMBER if grid == sources else Look.ICE
		var whole: bool = words[i] == "Together"
		if whole:
			bars.draw_line(Vector2(0, y + 1), Vector2(bars.size.x, y + 1), Look.LINE, 1.0)
		var lit := Look.INK if now > 0.0 or whole else Look.MUTED
		bars.draw_texture_rect(Icons.get_icon(SIGNS.get(words[i], "solar"), 22, ink if now > 0.0 else Look.MUTED), Rect2(2, y + 6, 22, 22), false)
		bars.draw_string(font, Vector2(34, y + 22), words[i], HORIZONTAL_ALIGNMENT_LEFT, name_w - 38.0, 16, lit)
		var x := name_w
		if not words[i + 1].is_empty():
			bars.draw_style_box(Look.box(Look.RAISED, 0, 0, 5), Rect2(x, y + 12, bar_w, 10))
			# The faint part is what it could be: full light, or switched on.
			var could: float = words[i + 2].to_float()
			if could > now:
				bars.draw_style_box(Look.box(Color(ink, 0.22), 0, 0, 5), Rect2(x, y + 12, maxf(bar_w*could/most, 10.0), 10))
			if now > 0.0:
				bars.draw_style_box(Look.box(ink, 0, 0, 5), Rect2(x, y + 12, maxf(bar_w*now/most, 10.0), 10))
			bars.draw_string(font, Vector2(x + bar_w + 14, y + 22), words[i + 1], HORIZONTAL_ALIGNMENT_LEFT, 80, 16, ink if now > 0.0 else Look.MUTED)
			x += bar_w + 84.0
		var note_text: String = words[i + 3] if grid == loads else "%s in full light, %s over a day" % [words[i + 2], words[i + 3]]
		bars.draw_string(bars.get_theme_default_font(), Vector2(x, y + 22), note_text, HORIZONTAL_ALIGNMENT_LEFT, maxf(bars.size.x - x, 40.0), 14, Look.MUTED)
		y += BAR_ROW

func _fill(grid: GridContainer, rows: Array) -> void:
	for child in grid.get_children():
		grid.remove_child(child)
		child.queue_free()
	for i in rows.size():
		for text in rows[i]:
			var label := Label.new()
			label.text = text
			if i == 0:
				label.theme_type_variation = "MutedLabel"
			grid.add_child(label)

## The opening's light cycle: full at 0, dark from 150 s to 450 s, every 600 s.
static func light_at(seconds: float) -> float:
	var phase := fposmod(seconds, DAY_S)
	return 1000.0*maxf(0.0, 1.0 - minf(phase, DAY_S - phase)/150.0)

## Generation and reserve every STEP_S from now on, at the load given.
static func forecast(p: Dictionary, now_s: float, load_w: float, ahead_s: float = AHEAD_S) -> Array[Dictionary]:
	var peak := peak_w(p)
	# Above the night the light never changes.
	var steady := absf(light_at(now_s) - float(p["irradiance_w_m2"])) > 1.0
	var reserve := float(p["reserve_j"])
	var out: Array[Dictionary] = []
	var t := 0.0
	while t <= ahead_s:
		var gen: float = peak*(float(p["irradiance_w_m2"]) if steady else light_at(now_s + t))/1000.0
		out.append({"s": t, "gen_w": gen, "reserve_j": reserve})
		reserve = clampf(reserve + (gen - load_w)*STEP_S, 0.0, float(p["capacity_j"]))
		t += STEP_S
	return out

## All sources together in full light.
static func peak_w(p: Dictionary) -> float:
	var known := FRAGMENT_PEAK_W + float(p.get("collector_peak_w", 0.0)) + float(p.get("fan_peak_w", 0.0))
	var light := float(p["irradiance_w_m2"])
	# The stern's own fan joins after docking; its share is what is left over.
	return maxf(known, float(p["generation_w"])*1000.0/light) if light > 1.0 else known

static func minutes(seconds: float) -> String:
	return "%.0f s" % seconds if seconds < 60.0 else "%.0f min" % (seconds/60.0)

static func outlook_text(p: Dictionary, ahead: Array[Dictionary], target: float) -> String:
	var load_w := float(p["load_w"])
	var day_kj := peak_w(p)*0.25*DAY_S/1000.0
	if load_w <= 0.0:
		var goal := target*float(p["capacity_j"])
		if float(p["reserve_j"]) >= goal:
			return "Everything is off and the battery has reached your %.0f%% target." % (100.0*target)
		for point in ahead:
			if point["reserve_j"] >= goal:
				return "Everything is off. The battery reaches %.0f%% in about %s." % [100.0*target, minutes(point["s"])]
		return "Everything is off. A whole day of light brings about %.1f kJ, so %.0f%% takes about %.0f days of 10 minutes." % [day_kj, 100.0*target, ceilf((goal - float(p["reserve_j"]))/1000.0/day_kj)]
	for point in ahead:
		if point["reserve_j"] <= 0.0:
			return "With these circuits on, the battery is empty in about %s, counting day and night." % minutes(point["s"])
	return "With these circuits on, the battery lasts for at least the next two days. It uses %.1f kJ a day and the sun brings %.1f kJ." % [load_w*DAY_S/1000.0, day_kj]

func source_rows() -> Array:
	var light := float(power["irradiance_w_m2"])/1000.0
	var rows := [["Source", "Now", "In full light", "Averaged over a day"]]
	var add := func(title: String, peak: float): rows.append([title, "%.1f W" % (peak*light), "%.1f W" % peak, "%.1f W" % (0.25*peak)])
	add.call("Surviving solar fragment", FRAGMENT_PEAK_W)
	var listed := 0.0
	if host.sim.has_method("get_research_knowledge"):
		for r in host.sim.get_research_knowledge():
			if r.get("collector_installed", false):
				listed += float(r.get("collector_peak_w", 0.0))
				add.call("Collector from %s" % Plain.lot(String(r["lot"])), float(r.get("collector_peak_w", 0.0)))
	var other := float(power.get("collector_peak_w", 0.0)) - listed
	if other > 0.001:
		add.call("Other collectors", other)
	if float(power.get("fan_peak_w", 0.0)) > 0.0:
		add.call("Refolded fan", float(power["fan_peak_w"]))
	var stern := peak_w(power) - FRAGMENT_PEAK_W - float(power.get("collector_peak_w", 0.0)) - float(power.get("fan_peak_w", 0.0))
	if stern > 0.1:
		add.call("Fans of the stern", stern)
	rows.append(["Together", "%.1f W" % float(power["generation_w"]), "%.1f W" % peak_w(power), "%.1f W" % (0.25*peak_w(power))])
	return rows

func load_rows() -> Array:
	var draw: PackedFloat64Array = host.sim.get_power_allocations()
	var rows := [["Circuit", "Now", "When on", "What needs it"]]
	for c in CIRCUITS:
		rows.append([c[1], "%.0f W" % draw[c[0]] if draw[c[0]] > 0.0 else "off", "%.0f W" % c[2] if c[2] > 0.0 else "as used", c[3]])
	rows.append(["Together", "%.0f W" % float(power["load_w"]), "", "A circuit draws this whether or not a test is running."])
	var job: Dictionary = host.sim.get_phase_cycle() if host.sim.has_method("get_phase_cycle") else {}
	if not job.is_empty():
		rows.append(["Running now", "", "", "%s on %s" % [String(job.get("operation", "a heating step")).replace("_", " "), job.get("lot", "a specimen")]])
	return rows

func target() -> float:
	return host.terminal.recovery.recharge_target_fraction if host.terminal.recovery != null else 0.9

func charge_words() -> String:
	return "Recharge to %.0f%%" % (100.0*goal())

## The player's own target, or nearly full once the battery is past it: a job may need more.
func goal() -> float:
	var charge: float = host.sim.get_stored_energy_j()/host.sim.get_energy_capacity_j()
	return target() if charge < target() or charge >= NEARLY_FULL else NEARLY_FULL

func present(p: Dictionary) -> void:
	power = p
	visible = not p.is_empty()
	if not visible:
		return
	course = forecast(p, float(host.sim.get_tick())/1.0e6, float(p["load_w"]))
	outlook.text = outlook_text(p, course, target())
	outlook.add_theme_color_override("font_color", Look.AMBER if outlook.text.contains("is empty in") else Look.INK)
	var key := var_to_str([source_rows(), load_rows()])
	if key != shown:
		shown = key
		_fill(sources, source_rows())
		_fill(loads, load_rows())
		for pair in [[from_bars, sources], [to_bars, loads]]:
			pair[0].custom_minimum_size.y = BAR_ROW*(pair[1].get_child_count()/pair[1].columns - 1)
			pair[0].queue_redraw()
	var full: bool = float(p["reserve_j"]) >= goal()*float(p["capacity_j"])
	var light := float(p["irradiance_w_m2"]) >= DAYLIGHT
	to_target.text = charge_words()
	to_target.disabled = full
	to_target.tooltip_text = "The battery is already there. Choose another target in Recovery." if full else "Turns everything off, lets time pass until the battery is there, then turns the same circuits back on"
	to_light.disabled = light
	to_light.tooltip_text = "It is light now" if light else "Turns everything off, lets time pass until morning, then turns the same circuits back on"
	var draw: PackedFloat64Array = host.sim.get_power_allocations()
	only_cpu.disabled = draw[2] <= 0.0 or draw[0] + draw[3] <= 0.0
	only_cpu.tooltip_text = "Turns the optics and the thermal circuit off: 25 W instead of 100 W"
	wake.visible = float(p["load_w"]) <= 0.0 and _sum(host.loads_before_sleep) > 0.0
	wake.disabled = p.get("depleted", false)
	wake.text = "Turn back on: " + ", ".join(CIRCUITS.filter(func(c): return host.loads_before_sleep.size() > c[0] and host.loads_before_sleep[c[0]] > 0.0).map(func(c): return String(c[1]).to_lower()))
	if note.text.is_empty():
		note.text = "Circuits you turn off, or that Hibernate turns off, stay off until you turn them on again."
	chart.queue_redraw()

static func _sum(values: PackedFloat64Array) -> float:
	var total := 0.0
	for v in values:
		total += v
	return total

func keep_computer() -> void:
	for circuit in [0, 3]:
		host.sim.allocate_power(circuit, 0.0)
	_done("Only the computer is on.")

func wake_up() -> void:
	for i in host.loads_before_sleep.size():
		host.sim.allocate_power(i, host.loads_before_sleep[i])
	_done("The same circuits are on again.")

func sleep_to_target() -> void:
	var wanted := goal()
	sleep_until(func(): return host.sim.get_stored_energy_j() >= wanted*host.sim.get_energy_capacity_j(), "The battery is at %.0f%%.", true)

func sleep_to_light() -> void:
	sleep_until(func(): return float(host.survival_energy()["irradiance_w_m2"]) >= DAYLIGHT, "It is light. The battery is at %.0f%%.", false)

## Everything off, time passes, and what was on comes back on. When something
## must not be left alone, nothing changes and the reason is shown.
func sleep_until(reached: Callable, message: String, charging: bool) -> void:
	if host.survival_energy().is_empty() or reached.call():
		return
	var spoils: String = host.time_lapse.spoils()
	if not spoils.is_empty():
		_done(spoils)
		return
	var was: PackedFloat64Array = host.sim.get_power_allocations()
	var awake := _sum(was) > 0.0
	host.hibernate()
	var why: String = host.terminal.recovery.recharge_blocker()
	if why == "Battery reserve is full." and not charging:
		why = ""
	if not why.is_empty():
		if awake:
			_restore(was)
		_done(why)
		return
	var from: int = host.sim.get_tick()
	for i in SLEEP_LIMIT:
		if reached.call() or not host.sim.advance_ticks(SLEEP_STEP_TICKS):
			break
	if awake:
		_restore(was)
	var words := message % (100.0*host.sim.get_stored_energy_j()/host.sim.get_energy_capacity_j()) if reached.call() else "Still short of the target. Sleep again to go on."
	_done("%s %s went by.%s" % [words, minutes(float(host.sim.get_tick() - from)/1.0e6), " The same circuits are on again." if awake else " Everything is still off."])

func _restore(was: PackedFloat64Array) -> void:
	for i in was.size():
		host.sim.allocate_power(i, was[i])

func _done(words: String) -> void:
	note.text = words
	host.last_command = words
	host._refresh()
	host.terminal.refresh()

func _draw_chart() -> void:
	if course.is_empty():
		return
	var box := Rect2(Vector2(44, 24), chart.size - Vector2(92, 44))
	var top := maxf(maxf(peak_w(power), float(power["load_w"])), 1.0)*1.1
	chart.draw_rect(box, Look.BASALT)
	var gen := PackedVector2Array()
	var held := PackedVector2Array()
	for point in course:
		var x := box.position.x + box.size.x*float(point["s"])/AHEAD_S
		gen.append(Vector2(x, box.end.y - box.size.y*float(point["gen_w"])/top))
		held.append(Vector2(x, box.end.y - box.size.y*float(point["reserve_j"])/float(power["capacity_j"])))
	for i in gen.size() - 1:
		if maxf(gen[i].y, gen[i + 1].y) < box.end.y - 0.01 or minf(gen[i].y, gen[i + 1].y) < box.end.y - 0.01:
			chart.draw_colored_polygon(PackedVector2Array([Vector2(gen[i].x, box.end.y + 0.5), gen[i], gen[i + 1], Vector2(gen[i + 1].x, box.end.y + 0.5)]), Color(Look.AMBER, 0.35))
	chart.draw_polyline(gen, Look.AMBER, 1.5, true)
	var load_y := box.end.y - box.size.y*float(power["load_w"])/top
	chart.draw_line(Vector2(box.position.x, load_y), Vector2(box.end.x, load_y), Look.RED, 2.0)
	chart.draw_polyline(held, Look.ICE, 2.0, true)
	var font := chart.get_theme_default_font()
	chart.draw_string(font, Vector2(0, box.position.y + 12), "%.0f W" % top, HORIZONTAL_ALIGNMENT_LEFT, 42, 12, Look.MUTED)
	chart.draw_string(font, Vector2(0, box.end.y), "0 W", HORIZONTAL_ALIGNMENT_LEFT, 42, 12, Look.MUTED)
	chart.draw_string(font, Vector2(box.end.x + 6, box.position.y + 12), "100%", HORIZONTAL_ALIGNMENT_LEFT, 42, 12, Look.ICE)
	chart.draw_string(font, Vector2(box.end.x + 6, box.end.y), "0%", HORIZONTAL_ALIGNMENT_LEFT, 42, 12, Look.ICE)
	for m in range(0, 21, 5):
		var x := box.position.x + box.size.x*m*60.0/AHEAD_S
		chart.draw_line(Vector2(x, box.end.y), Vector2(x, box.end.y + 4), Look.LINE)
		chart.draw_string(font, Vector2(x - 30, box.end.y + 17), "now" if m == 0 else "%d min" % m, HORIZONTAL_ALIGNMENT_CENTER, 60, 12, Look.MUTED)
	var keys := Vector2(box.end.x - 250, 14)
	for item in [["solar", Look.AMBER], ["circuits", Look.RED], ["battery", Look.ICE]]:
		chart.draw_rect(Rect2(keys - Vector2(0, 8), Vector2(10, 8)), item[1])
		chart.draw_string(font, keys + Vector2(15, 1), item[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Look.INK)
		keys.x += 84
