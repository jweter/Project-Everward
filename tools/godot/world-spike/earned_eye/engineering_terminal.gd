extends CanvasLayer
const Planner = preload("res://earned_eye/engineering_planner.gd")
const Readiness = preload("res://earned_eye/research_readiness.gd")
const Unlock = preload("res://earned_eye/unlock_notices.gd")
const Consumption = preload("res://earned_eye/consumption_warnings.gd")
const Plan = preload("res://earned_eye/engineering_plan.gd")
const PowerScreen = preload("res://earned_eye/power_screen.gd")
const MaterialBrowser = preload("res://earned_eye/material_browser.gd")
const ProjectBrowser = preload("res://earned_eye/project_browser.gd")
const OnePress = preload("res://earned_eye/one_press.gd")
const Hunches = preload("res://earned_eye/hunches.gd")
const Crossroads = preload("res://earned_eye/crossroads.gd")
const PlanStages = preload("res://earned_eye/plan_stages.gd")
const PartNeeds = preload("res://earned_eye/part_needs.gd")
const Plain = preload("res://earned_eye/plain_words.gd")
const WorkPanel = preload("res://earned_eye/work_panel.gd")
const PurposeGuide = preload("res://earned_eye/purpose_guidance.gd")
const SurveyNavigation = preload("res://earned_eye/survey_navigation.gd")
const ResearchEnergy = preload("res://earned_eye/research_energy_preview.gd")
const Methods = preload("res://earned_eye/analytical_methods.gd")
const XrfSpectrum = preload("res://earned_eye/xrf_spectrum.gd")
const Identity = preload("res://earned_eye/material_identity.gd")
const MaterialCatalog = preload("res://earned_eye/material_catalog.gd")
const CrashSite = preload("res://earned_eye/crash_site.gd")
const ExpeditionGuide = preload("res://earned_eye/expedition_guide.gd")
const RefitGuide = preload("res://earned_eye/refit_guide.gd")
const ProcessObservation = preload("res://earned_eye/process_observation.gd")
const CellLabPanel = preload("res://earned_eye/cell_lab_panel.gd")
const HardwareView = preload("res://earned_eye/hardware_view.gd")
const ProbePlan = preload("res://earned_eye/probe_plan.gd")
const UpgradeGallery = preload("res://earned_eye/upgrade_gallery.gd")
var upgrade_gallery: UpgradeGallery
var hardware_view: VBoxContainer
var probe_plan: Control
var plan_due := 0
const RecoveryPanel = preload("res://earned_eye/recovery_panel.gd")
var recovery: VBoxContainer
const FixItPanel = preload("res://earned_eye/fix_it_panel.gd")
var fix_it: VBoxContainer
var expedition:=ExpeditionGuide.new(self)
var refit:=RefitGuide.new(self)
const SavePanel = preload("res://earned_eye/save_panel.gd")
const TogetherPanel = preload("res://earned_eye/together_panel.gd")
const LabReports = preload("res://earned_eye/lab_reports.gd")
const MapScreen = preload("res://earned_eye/map_screen.gd")
const WorkersPanel = preload("res://earned_eye/workers_panel.gd")
var workers: VBoxContainer
var saves: VBoxContainer
var together: TogetherPanel
var map_screen: MapScreen
var survival_buttons: HBoxContainer
var cpu_button: Button
var sensor_button: Button
var thermal_button: Button
var sleep_button: Button
var mobility_buttons: HBoxContainer
var stow_button: Button
var forward_button: Button
var reverse_button: Button
var turn_buttons: HBoxContainer
var turn_left_button: Button
var turn_right_button: Button
var square_button: Button
var brake_button: Button
# Flight Recovery Mk I slice 5B: guided cold-gas hop controls.
var hop_row: VBoxContainer
var hop_distance: SpinBox
var hop_forward_button: Button
var hop_back_button: Button
var hop_status: Label
# Slice 5E: fixed destinations (the native core still gates each hop).
var hop_dest_button: Button
var hop_home_button: Button
## The rail beside every screen, most used first.
const RAIL := ["Ship", "Fix_It", "Materials", "Research", "Engineering", "Recovery", "Map", "Workers", "Hardware", "Power", "Observe", "Diagnostics", "Knowledge", "Together", "Saves"]
const MODULES := ["Engineering", "Power", "Materials", "Diagnostics", "Knowledge", "Research", "Observe", "Hardware"]
var process_view: VBoxContainer
var host: Node
var research_body: VBoxContainer
var cell_lab: VBoxContainer
var cell_lab_toggle: Button
var sample_picker: OptionButton
## The specimens in the picker, by the names the simulation gives them.
var sample_lots: PackedStringArray = []
var sample_words: PackedStringArray = []
var sample_need: Label
## The pieces of the chosen rock; the list above it has one row for each rock.
var piece_row: HBoxContainer
var piece_picker: OptionButton
var piece_lots: PackedStringArray = []
var piece_note: Label
var sample_identity: Label
var rock_evidence := {}
## Every piece behind a row, by the piece the row stands for.
var row_pieces := {}
var work_panel: Control
var load_row: HBoxContainer
var load_status: Label
var load_button: Button
var unload_button: Button
var load_note: Label
var crossroads: Crossroads    # what the player said comes first
var hunches: Hunches          # what the player expects a test to show
var press: OnePress           # one press for a whole stage of tests
var press_button: Button
var press_note: Label
var press_log: Label
var by_hand: VBoxContainer     # every single control, for a player who wants them
var by_hand_toggle: Button
var card: Dictionary = {}      # what NEXT says at the moment
var pending_load := ""        # waiting for the arm to unfold
var load_message := ""
var question_picker: ItemList
var research_info: Label
## Every setup requirement for the selected question at once; rows only navigate.
var readiness_box: VBoxContainer
## D11: what the selected step uses up, shown before it is run.
var research_consumption: Label
var readiness_rows: Array[Dictionary] = []
var research_power_row: HFlowContainer
var research_circuit_buttons: Dictionary = {}
var research_tool_button: Button
var research_power_feedback: Label
var research_work_label: Label
const RECORD := "The full record of this sample, and comparing it"
var record_toggle: Button
var sample_picture: TextureRect
var research_facts: VBoxContainer
var rock_book: RockBook
var research_work_bar: ProgressBar
var method_reference: Label
var xrf_spectrum: Control
var xrf_report_button: CheckButton
var xrf_report: Label
var xrf_report_lot: String=""
var research_journal: Label
var specimen_summary: Label
var comparison_picker: OptionButton
var comparison_summary: Label
var hypothesis_summary: Label
var hypothesis_button: Button
var hypothesis_plan: Dictionary={}
var comparison_lot:=""
var comparison_options: PackedStringArray=[]
var specimen_next: Button
var specimen_view_button: Button
var observed_specimen_lot:=""
## The finished test that Observe shows: the newest one, or the one asked for.
var observed_test: Dictionary={}
var observed_due:=true
## Cell lot to [what Observe last showed of it, the newest test when it last changed].
var seen_cells: Dictionary={}
var specimen_next_id:=""
var research_run: Button
var research_stage: Button
var crusher_seat: Button
var crusher_low: Button
var crusher_high: Button
var crusher_top: Button
var crusher_release: Button
var crusher_status: Label
var research_lot := ""
var research_id := ""
var research_rows: Array = []
var displayed_research_ids: PackedStringArray=[]
var seen_question_states: Dictionary={}
var newly_ready_questions: Dictionary={}
var lab_reports_seen: int=-1
## D03: lot:question -> question text of the step whose result unlocked it.
var unlock_causes: Dictionary={}
## lot -> question text of the most recently finished step on that lot.
var last_completed: Dictionary={}
## lot:question keys that have been ready at least once this session.
var ever_ready: Dictionary={}
var unlock_seq:=0
var research_unlock: Label
var research_unlock_go: Button
var research_message := ""
var module_tabs: VBoxContainer
var module_scroll: ScrollContainer
const Look = preload("res://earned_eye/interface_theme.gd")
const Readout = preload("res://earned_eye/readout.gd")
const RockBook = preload("res://earned_eye/rock_book.gd")
const GuidanceCard = preload("res://earned_eye/guidance_card.gd")
## Styled view of data_label, which keeps the plain report text.
var data_view: VBoxContainer
var power_screen: PowerScreen
var guidance_card: PanelContainer
const ItemPictures = preload("res://earned_eye/item_pictures.gd")
const Icons = preload("res://earned_eye/icons.gd")
const ReserveStrip = preload("res://earned_eye/reserve_strip.gd")
var reserve_strip: HBoxContainer
var hold_button: Button
var header_line: HBoxContainer
var header_title: Label
var header_fitted: Array = []
const MenuBackdrop = preload("res://earned_eye/menu_backdrop.gd")
var backdrop: MenuBackdrop
const ConditionScreen = preload("res://earned_eye/condition_screen.gd")
var health: ConditionScreen
const NoteView = preload("res://earned_eye/note_view.gd")
const PrettyList = preload("res://earned_eye/pretty_list.gd")
const PlanLine = preload("res://earned_eye/plan_line.gd")
const TEST_SIGNS := {"inspect": "look", "electrical": "resistance", "conductivity": "resistance", "thermal": "thermal", "melt": "melt", "crush": "crush", "higher_load": "weight", "fragments": "grind", "scan_xrf": "xray", "calibrate_xrf": "xray", "install_xrf": "xray", "measure_density": "weigh", "drop_test": "drop", "outgas_test": "gas", "capture_gas": "gas", "tap_test": "sound_test", "install_vibration": "sound_test", "cast_blank": "cast", "refine": "refine", "qualify_pv": "solar", "install_fragment_screen": "grind", "bias": "bias", "reverse_bias": "bias"}
const ShipScreen = preload("res://earned_eye/ship_screen.gd")
var ship: ShipScreen
## The launched game opens the computer on this screen the first time.
var landing := ""
var answer_box: PanelContainer
var answer_text: Label
var answer_left := 0.0
var foot: PanelContainer
const FOOT_HEIGHT := 46.0
var last_answers: Array[String] = []
var guidance: Label
var guidance_button: Button
var engineering_body: HSplitContainer
var data_scroll: ScrollContainer
var data_label: Label
var material_browser: MaterialBrowser
var material_filter_row: HFlowContainer
var material_filter: OptionButton
var material_filter_key := "all"
var active_module := "Engineering"
var latest_snapshot: Dictionary = {}
var menu: PanelContainer
var projects: ProjectBrowser
var project_head: Label
var project_badge: HBoxContainer
var detail: Label
## Ordered, color-coded step list for the inspected project (owner request 2026-12-20).
var plan_box: VBoxContainer
var plan_go: Button
var detail_toggle: Button
var plan_stages: Array[Dictionary] = []
var press_asking := false      # the running stage wants to know what comes next
var current_plan: Dictionary = {}
var telemetry: Label
var selected_label: Label
var select_button: Button
var power_button: Button
var research_link: Button
var entries: Array[Dictionary] = []
var inspected_id := ""
var chosen_id := ""
var last_energy: Variant = null
var observed_delta: Variant = null
var refresh_clock := 0.0

func mount(eye: Node) -> void:
	Look.wrap_tooltips(get_tree())
	host = eye
	layer = 5
	backdrop = MenuBackdrop.new()
	add_child(backdrop)
	menu = PanelContainer.new()
	add_child(menu)
	menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	menu.theme = Look.theme()
	menu.add_theme_stylebox_override("panel", Look.box(Color.TRANSPARENT, 18, 10, 0))
	menu.visibility_changed.connect(func(): backdrop.visible = menu.visible)
	var layout := VBoxContainer.new()
	menu.add_child(layout)
	var header := HBoxContainer.new()
	layout.add_child(header)
	header_line = header
	var title := Look.text("Everward", 25, Look.INK, true)
	header_title = title
	title.tooltip_text = "The probe's onboard computer. Press F6 to report a problem."
	title.mouse_filter = Control.MOUSE_FILTER_PASS
	header.add_child(title)
	var space := Control.new()
	space.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(space)
	var close := Button.new()
	close.text = "Close [Tab]"
	close.pressed.connect(toggle)
	header.add_child(close)
	telemetry = Label.new()
	telemetry.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	layout.add_child(telemetry)
	if host.interface_cues != null:
		reserve_strip = ReserveStrip.new()
		header.add_child(reserve_strip)
		header.move_child(reserve_strip, 1)
		header.add_theme_constant_override("separation", 14)
		hold_button = Button.new()
		hold_button.toggle_mode = true
		hold_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		hold_button.toggled.connect(func(on: bool): host.hold_waived = on; refresh_hold())
		reserve_strip.add_child(hold_button)
		hold_button.hide()
	var frame := HBoxContainer.new()
	frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	frame.add_theme_constant_override("separation", 12)
	layout.add_child(frame)
	module_tabs = VBoxContainer.new()
	var rail := VBoxContainer.new()
	rail.custom_minimum_size.x = 124
	module_tabs.add_theme_constant_override("separation", 1)
	frame.add_child(rail)
	rail.add_child(module_tabs)
	# Everything beside the navigation rail.
	layout = VBoxContainer.new()
	layout.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	frame.add_child(layout)
	for module in RAIL.filter(func(m): return m in MODULES or host.integrated_awakening):
		var button := Button.new()
		button.text = "Saves [F5]" if module == "Saves" else module
		button.set_meta("module", module)
		button.theme_type_variation = "NavButton"
		button.icon = Icons.get_icon(module, 24, Color.WHITE)
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.toggle_mode = true
		button.button_pressed = module == active_module
		button.pressed.connect(show_module.bind(module))
		module_tabs.add_child(button)
	work_panel = WorkPanel.new()
	rail.add_child(work_panel)
	# A wide window has room for a bigger live picture in the rail.
	menu.resized.connect(func():
		rail.custom_minimum_size.x=clampf(menu.size.x*0.128,142.0,240.0)
		fit_header.call_deferred()
		# In a low window the buttons close up, so that all of them stay in view.
		var low: bool=menu.size.y<640.0
		for button in module_tabs.get_children():
			button.add_theme_font_size_override("font_size",15 if low else 17)
			button.add_theme_constant_override("icon_max_width",18 if low else 22)
			button.custom_minimum_size.y=26.0 if low else clampf(menu.size.y*0.045,30.0,38.0))
	work_panel.mount(host)
	guidance_card = GuidanceCard.new()
	layout.add_child(guidance_card)
	guidance = guidance_card.source
	guidance_button = guidance_card.button
	guidance_button.pressed.connect(follow_guidance)
	guidance_card.leave.pressed.connect(leave_pressed)
	guidance_card.visible = host.integrated_awakening
	module_scroll=ScrollContainer.new()
	module_scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	module_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	module_scroll.follow_focus=true
	layout.add_child(module_scroll)
	var content:=VBoxContainer.new()
	content.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	content.size_flags_vertical=Control.SIZE_EXPAND_FILL
	module_scroll.add_child(content)
	crossroads = Crossroads.new()
	crossroads.taken_way.connect(refresh)
	content.add_child(crossroads)
	# Wrapped texts can grow the page after the scroll area has measured it. It then
	# keeps the old length, and the end of the page cannot be reached. Measure again.
	content.resized.connect(func(): module_scroll.queue_sort.call_deferred())
	# The player drags the bar between the list and the plan.
	var body := HSplitContainer.new()
	body.add_theme_constant_override("separation", 14)
	engineering_body = body
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(body)
	var list_scroll := ScrollContainer.new()
	list_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	list_scroll.custom_minimum_size = Vector2(300,190)
	list_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_scroll.size_flags_stretch_ratio = 0.8
	list_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(list_scroll)
	projects = ProjectBrowser.new()
	projects.inspected.connect(inspect_id)
	list_scroll.add_child(projects)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.custom_minimum_size.x = 320
	body.add_child(right)
	project_head = Label.new()
	project_head.theme_type_variation = "HeadingLabel"
	project_head.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	right.add_child(project_head)
	project_badge = HBoxContainer.new()
	right.add_child(project_badge)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.y=150
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(scroll)
	var detail_stack := VBoxContainer.new()
	detail_stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(detail_stack)
	plan_box = VBoxContainer.new()
	plan_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_stack.add_child(plan_box)
	detail = Label.new()
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_toggle = Button.new()
	detail_toggle.toggle_mode = true
	detail_toggle.text = "▸ Technical details"
	detail_toggle.toggled.connect(func(on: bool):
		detail.visible = on
		detail_toggle.text = ("▾ " if on else "▸ ") + "Technical details")
	detail_stack.add_child(detail_toggle)
	detail.hide()
	detail_stack.add_child(detail)
	plan_go = Button.new()
	plan_go.text = "Go to next step"
	plan_go.pressed.connect(go_to_plan_step)
	right.add_child(plan_go)
	select_button = Button.new()
	select_button.text = "Make this my active project"
	select_button.pressed.connect(select_inspected)
	right.add_child(select_button)
	power_button = Button.new()
	power_button.text = "Run optical power test"
	power_button.pressed.connect(run_optical_test)
	right.add_child(power_button)
	research_link = Button.new()
	research_link.text = "Open related research question"
	research_link.pressed.connect(open_related_research)
	right.add_child(research_link)
	material_browser=MaterialBrowser.new()
	material_browser.research_asked.connect(test_specimen)
	material_browser.picture_asked.connect(show_test_picture)
	content.add_child(material_browser)
	material_browser.hide()
	material_filter_row=material_browser.toolbar
	material_filter=OptionButton.new()
	material_filter.fit_to_longest_item=false
	material_filter.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	for label in MaterialCatalog.FILTER_LABELS:
		material_filter.add_item(label)
	material_filter.item_selected.connect(select_material_filter)
	material_filter_row.add_child(material_filter)
	data_scroll = ScrollContainer.new()
	data_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	data_scroll.custom_minimum_size.y=180
	content.add_child(data_scroll)
	data_label = Label.new()
	data_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	data_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	data_label.hide()
	content.add_child(data_label)
	health = ConditionScreen.new()
	health.host = host
	data_scroll.get_parent().add_child(health)
	data_scroll.get_parent().move_child(health, data_scroll.get_index())
	health.hide()
	rock_book = RockBook.new()
	rock_book.asked.connect(test_specimen)
	data_scroll.get_parent().add_child(rock_book)
	data_scroll.get_parent().move_child(rock_book, data_scroll.get_index())
	rock_book.hide()
	rock_book.method_toggle.toggled.connect(func(_on: bool): show_module("Knowledge"))
	data_view = Readout.new()
	data_view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	data_scroll.add_child(data_view)
	power_screen=PowerScreen.new(host)
	power_screen.hide()
	content.add_child(power_screen)
	data_scroll.hide()
	if host.integrated_awakening:
		survival_buttons = HBoxContainer.new()
		content.add_child(survival_buttons)
		cpu_button = Button.new()
		sensor_button = Button.new()
		thermal_button = Button.new()
		sleep_button = Button.new()
		sleep_button.text = "Hibernate"
		sleep_button.icon = Icons.get_icon("moon", 24, Color.WHITE)
		for b in [cpu_button,sensor_button,thermal_button,sleep_button]:
			survival_buttons.add_child(b)
		cpu_button.pressed.connect(toggle_survival_circuit.bind(2))
		sensor_button.pressed.connect(toggle_survival_circuit.bind(0))
		thermal_button.pressed.connect(toggle_survival_circuit.bind(3))
		sleep_button.pressed.connect(func(): host.hibernate())
		survival_buttons.hide()
		mobility_buttons=HBoxContainer.new()
		content.add_child(mobility_buttons)
		stow_button=Button.new()
		stow_button.text="Stow arms"
		forward_button=Button.new()
		forward_button.text="Drive forward (400 J)"
		reverse_button=Button.new()
		reverse_button.text="Drive back (400 J)"
		brake_button=Button.new()
		brake_button.text="Brake"
		for b in [stow_button,forward_button,reverse_button,brake_button]:
			mobility_buttons.add_child(b)
		stow_button.pressed.connect(stow_for_trial)
		forward_button.pressed.connect(request_trial.bind(1))
		reverse_button.pressed.connect(request_trial.bind(-1))
		brake_button.pressed.connect(func():
			if recovery!=null:
				recovery.jose_cancel("Brake pressed; you have the wheel.")
			host.sim.stop_ground_trial()
			refresh())
		mobility_buttons.hide()
		turn_buttons=HBoxContainer.new()
		content.add_child(turn_buttons)
		turn_left_button=Button.new()
		turn_left_button.text="Turn left (400 J)"
		turn_left_button.tooltip_text="Turn on the spot, up to 15° per pulse. Key A in the optical view."
		turn_right_button=Button.new()
		turn_right_button.text="Turn right (400 J)"
		turn_right_button.tooltip_text="Turn on the spot, up to 15° per pulse. Key D in the optical view."
		square_button=Button.new()
		square_button.text="Square up (400 J)"
		square_button.tooltip_text="Turn back toward 0°, up to 15° per pulse. The arm's work points and the thruster need the probe square on the drive line."
		for b in [turn_left_button,turn_right_button,square_button]:
			turn_buttons.add_child(b)
		turn_left_button.pressed.connect(request_turn.bind(-1))
		turn_right_button.pressed.connect(request_turn.bind(1))
		square_button.pressed.connect(request_square_up)
		turn_buttons.hide()
		hop_row=VBoxContainer.new()
		content.add_child(hop_row)
		var hop_buttons:=HBoxContainer.new()
		hop_row.add_child(hop_buttons)
		var hop_label:=Label.new()
		hop_label.text="Hop (m)"
		hop_distance=SpinBox.new()
		hop_distance.min_value=0.10
		hop_distance.max_value=4.90
		hop_distance.step=0.05
		hop_distance.value=1.00
		hop_distance.value_changed.connect(func(_v): refresh_hop_controls())
		hop_forward_button=Button.new()
		hop_forward_button.text="Hop +X"
		hop_back_button=Button.new()
		hop_back_button.text="Hop -X"
		for b in [hop_label,hop_distance,hop_forward_button,hop_back_button]:
			hop_buttons.add_child(b)
		hop_forward_button.pressed.connect(request_hop.bind(1))
		hop_back_button.pressed.connect(request_hop.bind(-1))
		var dest_buttons:=HBoxContainer.new()
		hop_row.add_child(dest_buttons)
		hop_dest_button=Button.new()
		hop_dest_button.text="Hop to outcrop D (%.2f m -X)" % absf(float(CrashSite.DEST["hop_x"]))
		hop_home_button=Button.new()
		hop_home_button.text="Hop back to the crash site"
		for b in [hop_dest_button,hop_home_button]:
			b.disabled=true
			dest_buttons.add_child(b)
		hop_dest_button.pressed.connect(request_hop_to.bind(float(CrashSite.DEST["hop_x"])))
		hop_home_button.pressed.connect(request_hop_to.bind(0.0))
		hop_status=Label.new()
		hop_status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		hop_row.add_child(hop_status)
		hop_row.hide()
		if host.interface_cues != null:
			host.interface_cues.add_controls(header, content)
			header.move_child(close, -1)
			# Controls first: they were below the fold under the report.
			content.move_child(survival_buttons, 0)
			content.move_child(power_screen, 1)
			content.move_child(mobility_buttons, 2)
			content.move_child(turn_buttons, 3)
			content.move_child(hop_row, 4)
			content.move_child(host.interface_cues.levels, 5)
	research_body = VBoxContainer.new()
	research_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(research_body)
	# The specimen itself beside what is known of it.
	var sample_head := HBoxContainer.new()
	sample_head.add_theme_constant_override("separation", 14)
	research_body.add_child(sample_head)
	var well := PanelContainer.new()
	well.add_theme_stylebox_override("panel", Look.box(Look.BASALT.darkened(0.12), 4, 4, 9))
	well.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	sample_head.add_child(well)
	sample_picture = TextureRect.new()
	sample_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sample_picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	sample_picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	sample_picture.custom_minimum_size = Vector2(112, 104)
	well.add_child(sample_picture)
	research_facts = VBoxContainer.new()
	research_facts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sample_head.add_child(research_facts)
	var sample_row := HBoxContainer.new()
	research_facts.add_child(sample_row)
	var sample_title := Label.new()
	sample_title.text = "Sample:"
	sample_row.add_child(sample_title)
	sample_picker = OptionButton.new()
	sample_picker.fit_to_longest_item=false
	sample_picker.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	sample_picker.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	sample_picker.item_selected.connect(pick_sample)
	sample_row.add_child(sample_picker)
	piece_row = HBoxContainer.new()
	research_facts.add_child(piece_row)
	var piece_title := Label.new()
	piece_title.text = "Piece:"
	piece_row.add_child(piece_title)
	piece_picker = OptionButton.new()
	piece_picker.fit_to_longest_item = false
	piece_picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	piece_picker.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	piece_picker.tooltip_text = "All pieces of one rock are the same material. Only what you already did to them differs."
	piece_picker.item_selected.connect(func(i): choose_lot(piece_lots[i]))
	piece_row.add_child(piece_picker)
	piece_note = Label.new()
	piece_note.theme_type_variation = "MutedLabel"
	piece_row.add_child(piece_note)
	piece_row.hide()
	sample_identity = Label.new()
	sample_identity.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sample_identity.theme_type_variation = "MutedLabel"
	sample_identity.hide()
	research_facts.add_child(sample_identity)
	sample_need = Label.new()
	sample_need.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sample_need.hide()
	research_facts.add_child(sample_need)
	# What is in the fixture, and one button that gets the chosen specimen in.
	load_row = HBoxContainer.new()
	research_facts.add_child(load_row)
	load_status = Label.new()
	load_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	load_status.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	load_row.add_child(load_status)
	load_button = Button.new()
	load_button.text = "Load this specimen"
	load_button.pressed.connect(load_specimen)
	load_row.add_child(load_button)
	unload_button = Button.new()
	unload_button.text = "Unload"
	unload_button.pressed.connect(func(): crusher_command("release"))
	load_row.add_child(unload_button)
	load_note = Label.new()
	load_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	research_facts.add_child(load_note)
	var research_split := HBoxContainer.new()
	research_split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	research_body.add_child(research_split)
	question_picker = ItemList.new()
	question_picker.custom_minimum_size=Vector2(300,190)
	question_picker.item_selected.connect(acknowledge_question)
	PrettyList.new().dress(question_picker, func(i): return TEST_SIGNS.get(displayed_research_ids[i], "question") if i < displayed_research_ids.size() else "")
	var question_box := VBoxContainer.new()
	research_split.add_child(question_box)
	var question_title := Label.new()
	question_title.text = "What you can find out"
	question_title.theme_type_variation = "HeadingLabel"
	question_title.tooltip_text = "Each line is a test for the chosen sample. Pick one: what it needs and what it tells you is on the right."
	question_title.mouse_filter = Control.MOUSE_FILTER_PASS
	question_box.add_child(question_title)
	var question_key := Label.new()
	question_key.text = "Pick a test for this sample.\nYellow: ready. Red: something is missing.\nGreen: done."
	question_key.theme_type_variation = "MutedLabel"
	question_box.add_child(question_key)
	question_key.hide()   # each row wears its own mark
	question_picker.size_flags_vertical = Control.SIZE_EXPAND_FILL
	question_box.add_child(question_picker)
	var research_right := VBoxContainer.new()
	research_right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	research_split.add_child(research_right)
	# D03: what the last result unlocked, with a navigation-only shortcut.
	research_unlock = Label.new()
	research_unlock.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	research_unlock.add_theme_color_override("font_color", Look.GREEN)
	research_unlock.hide()
	research_right.add_child(research_unlock)
	research_unlock_go = Button.new()
	research_unlock_go.text = "Show newly unlocked step"
	research_unlock_go.hide()
	research_unlock_go.pressed.connect(show_first_unlock)
	research_right.add_child(research_unlock_go)
	# Pin the selected question and native readiness above the scrollable evidence log.
	research_info = Label.new()
	research_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	research_right.add_child(research_info)
	NoteView.new().follow(research_info)
	research_consumption = Label.new()
	research_consumption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	research_consumption.add_theme_color_override("font_color", Look.AMBER)
	research_consumption.hide()
	research_right.add_child(research_consumption)
	hunches = Hunches.new()
	research_right.add_child(hunches)
	hunches.called.connect(refresh)
	press_button = Button.new()
	press_button.text = OnePress.SINGLE
	press_button.theme_type_variation = "PrimaryButton"
	press_button.pressed.connect(press_once)
	research_right.add_child(press_button)
	press_note = Label.new()
	press_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	press_note.theme_type_variation = "MutedLabel"
	research_right.add_child(press_note)
	press_log = Label.new()
	press_log.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	press_log.add_theme_color_override("font_color", Look.GREEN)
	research_right.add_child(press_log)
	by_hand_toggle = Button.new()
	by_hand_toggle.toggle_mode = true
	by_hand_toggle.toggled.connect(func(on: bool):
		by_hand.visible = on
		by_hand_toggle.text = ("▾ " if on else "▸ ") + BY_HAND)
	by_hand_toggle.text = "▸ " + BY_HAND
	research_right.add_child(by_hand_toggle)
	by_hand = VBoxContainer.new()
	research_right.add_child(by_hand)
	if host.integrated_awakening:
		press = OnePress.new(self)
		by_hand.hide()
	else:
		for part in [press_button, press_note, press_log, by_hand_toggle]:
			part.hide()
	readiness_box = VBoxContainer.new()
	by_hand.add_child(readiness_box)
	# Keep prerequisites beside the selected experiment, not in another tab.
	var switches_title := Label.new()
	switches_title.text = "SWITCHES: the circuits and the tool this test needs"
	switches_title.theme_type_variation = "MutedLabel"
	by_hand.add_child(switches_title)
	research_power_row = HFlowContainer.new()
	by_hand.add_child(research_power_row)
	for pair in [[2,"CPU"],[0,"Optics"],[3,"Thermal"]]:
		var control := Button.new()
		control.pressed.connect(toggle_research_circuit.bind(pair[0]))
		research_power_row.add_child(control)
		research_circuit_buttons[pair[0]]=control
	research_tool_button=Button.new()
	research_tool_button.pressed.connect(toggle_research_tool)
	research_power_row.add_child(research_tool_button)
	research_power_feedback=Label.new()
	research_power_feedback.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	by_hand.add_child(research_power_feedback)
	research_work_label=Label.new()
	research_work_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	# The header shows the battery all the time; the full budget belongs to the switches.
	(by_hand if press != null else research_right).add_child(research_work_label)
	research_work_bar=ProgressBar.new()
	research_work_bar.show_percentage=false
	research_work_bar.custom_minimum_size.y=8
	(by_hand if press != null else research_right).add_child(research_work_bar)
	var info_scroll := ScrollContainer.new()
	info_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	info_scroll.custom_minimum_size.y=156
	if press != null:
		# What the tests found stands at the top; the raw record opens on request.
		record_toggle = Button.new()
		record_toggle.toggle_mode = true
		record_toggle.text = "▸ " + RECORD
		record_toggle.toggled.connect(func(on: bool):
			info_scroll.visible = on
			record_toggle.text = ("▾ " if on else "▸ ") + RECORD)
		research_right.add_child(record_toggle)
		info_scroll.hide()
	research_right.add_child(info_scroll)
	var info_box := VBoxContainer.new()
	info_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_scroll.add_child(info_box)
	xrf_spectrum=XrfSpectrum.new()
	if press != null:
		research_right.add_child(xrf_spectrum)
		research_right.move_child(xrf_spectrum, record_toggle.get_index())
	else:
		info_box.add_child(xrf_spectrum)
	xrf_spectrum.hide()
	method_reference=Label.new()
	method_reference.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	info_box.add_child(method_reference)
	method_reference.hide()
	specimen_summary=Label.new()
	specimen_summary.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	info_box.add_child(specimen_summary)
	specimen_next=Button.new()
	specimen_next.text="Select recommended investigation"
	specimen_next.disabled=true
	specimen_next.pressed.connect(select_specimen_next)
	info_box.add_child(specimen_next)
	var compare_title:=Label.new()
	compare_title.text="COMPARE INDEPENDENT SPECIMENS"
	info_box.add_child(compare_title)
	comparison_picker=OptionButton.new()
	comparison_picker.item_selected.connect(pick_comparison)
	info_box.add_child(comparison_picker)
	comparison_summary=Label.new()
	comparison_summary.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	info_box.add_child(comparison_summary)
	hypothesis_summary=Label.new()
	hypothesis_summary.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	info_box.add_child(hypothesis_summary)
	hypothesis_button=Button.new()
	hypothesis_button.text="Select discriminating experiment"
	hypothesis_button.disabled=true
	hypothesis_button.pressed.connect(select_hypothesis_experiment)
	info_box.add_child(hypothesis_button)
	specimen_view_button=Button.new()
	specimen_view_button.text="Look at it closely"
	specimen_view_button.disabled=true
	specimen_view_button.pressed.connect(open_specimen_view)
	sample_row.add_child(specimen_view_button)
	research_journal = Label.new()
	research_journal.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info_box.add_child(research_journal)
	research_stage = Button.new()
	research_stage.text = "Stage specimen for optical inspection"
	research_stage.pressed.connect(stage_research)
	by_hand.add_child(research_stage)
	crusher_status = Label.new()
	crusher_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	by_hand.add_child(crusher_status)
	var crusher_row := HBoxContainer.new()
	by_hand.add_child(crusher_row)
	crusher_seat = Button.new()
	crusher_seat.text = "Seat / test contacts"
	crusher_seat.pressed.connect(func(): crusher_command("seat"))
	crusher_row.add_child(crusher_seat)
	crusher_low = Button.new()
	crusher_low.text = "250 N"
	crusher_low.pressed.connect(func(): crusher_command("low"))
	crusher_row.add_child(crusher_low)
	crusher_high = Button.new()
	crusher_high.text = "750 N"
	crusher_high.pressed.connect(func(): crusher_command("high"))
	crusher_row.add_child(crusher_high)
	crusher_top = Button.new()
	crusher_top.text = "1500 N"
	crusher_top.tooltip_text = "The strong press. No rock found here so far should stand this."
	crusher_top.pressed.connect(func(): crusher_command("top"))
	crusher_top.hide()
	crusher_row.add_child(crusher_top)
	crusher_release = Button.new()
	crusher_release.text = "Release"
	crusher_release.pressed.connect(func(): crusher_command("release"))
	crusher_row.add_child(crusher_release)
	research_run = Button.new()
	research_run.text = "Run selected experiment"
	research_run.disabled = true
	research_run.pressed.connect(run_research)
	by_hand.add_child(research_run)
	xrf_report_button=CheckButton.new()
	xrf_report_button.text="Show scientific XRF report"
	xrf_report_button.hide()
	research_right.add_child(xrf_report_button)
	xrf_report=Label.new()
	xrf_report.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	xrf_report.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	xrf_report.hide()
	research_body.add_child(xrf_report)
	xrf_report_button.toggled.connect(func(enabled: bool): xrf_report.visible=enabled and not xrf_report.text.is_empty())
	# Separate, collapsed-by-default section: the cell lab's four-role bench
	# otherwise overwhelms ordinary single-specimen Research by default.
	cell_lab_toggle=Button.new()
	cell_lab_toggle.toggle_mode=true
	cell_lab_toggle.text="▸ Experimental Cell Lab (build and test a battery cell)"
	research_body.add_child(cell_lab_toggle)
	cell_lab = CellLabPanel.new()
	cell_lab.visible=false
	cell_lab_toggle.toggled.connect(func(enabled: bool):
		cell_lab.visible=enabled
		cell_lab_toggle.text=("▾ " if enabled else "▸ ")+"Experimental Cell Lab (build and test a battery cell)"
		if enabled:
			cell_lab.refresh())
	research_body.add_child(cell_lab)
	cell_lab.mount(host)
	research_body.hide()
	process_view = ProcessObservation.new()
	process_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(process_view)
	process_view.mount()
	process_view.hide()
	if host.integrated_awakening:
		upgrade_gallery = UpgradeGallery.new()
		upgrade_gallery.size_flags_vertical = Control.SIZE_EXPAND_FILL
		content.add_child(upgrade_gallery)
		upgrade_gallery.mount(host)
		upgrade_gallery.hide()
		upgrade_gallery.open_details.toggled.connect(func(_on: bool): show_hardware(); refresh_process_view())
		probe_plan = ProbePlan.new()
		content.add_child(probe_plan)
		probe_plan.hide()
	hardware_view = HardwareView.new()
	hardware_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(hardware_view)
	hardware_view.mount(host)
	hardware_view.hide()
	if probe_plan != null:
		hardware_view.news_forgotten.connect(probe_plan.forget)
	if host.integrated_awakening:
		recovery = RecoveryPanel.new()
		content.add_child(recovery)
		recovery.mount(host)
		recovery.hide()
		fix_it = FixItPanel.new()
		content.add_child(fix_it)
		fix_it.mount(self)
		fix_it.hide()
		workers = WorkersPanel.new()
		content.add_child(workers)
		workers.hide()
		ship = ShipScreen.new()
		content.add_child(ship)
		ship.mount(host)
		ship.opened.connect(show_module)
		ship.surface_toggle.toggled.connect(func(_on): refresh_navigation())
		ship.hide()
		map_screen = MapScreen.new()
		content.add_child(map_screen)
		map_screen.mount(host)
		map_screen.hide()
		together = TogetherPanel.new()
		content.add_child(together)
		together.mount(host)
		together.hide()
		saves = SavePanel.new()
		saves.size_flags_vertical = Control.SIZE_EXPAND_FILL
		content.add_child(saves)
		saves.mount(host)
		saves.hide()
	menu.visibility_changed.connect(refresh_process_view)
	# The foot of the computer: the active project, and for a few seconds in its place
	# what the last button did. It keeps its height, so an answer never covers a
	# button and never moves one from under the mouse.
	foot = PanelContainer.new()
	foot.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	foot.custom_minimum_size.y = FOOT_HEIGHT
	layout.add_child(foot)
	selected_label = Label.new()
	selected_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	selected_label.max_lines_visible = 2
	selected_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_WORD_ELLIPSIS
	selected_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	selected_label.theme_type_variation = "MutedLabel"
	foot.add_child(selected_label)
	answer_box = PanelContainer.new()
	answer_box.add_theme_stylebox_override("panel", Look.box(Look.RAISED, 12, 2, 4, Look.LINE))
	foot.add_child(answer_box)
	answer_text = Label.new()
	answer_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	answer_text.max_lines_visible = 2
	answer_text.text_overrun_behavior = TextServer.OVERRUN_TRIM_WORD_ELLIPSIS
	answer_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	answer_text.add_theme_font_size_override("font_size", 14)
	answer_text.mouse_filter = Control.MOUSE_FILTER_PASS   # so that a cut text can be read in full
	answer_box.add_child(answer_text)
	answer_box.hide()
	menu.show()
	refresh()

## The workers themselves are set up after this menu, so their screen waits until it is opened.
func _mount_workers() -> void:
	if workers.host == null:
		workers.mount(host)

## F5 from anywhere, or the Recovery shortcut: the Saves tab with the name box ready.
func open_saves() -> void:
	if saves == null:
		return
	menu.show()
	show_module("Saves")
	saves.focus_name()

func toggle() -> void:
	menu.visible = not menu.visible
	if menu.visible and not landing.is_empty():
		show_module(landing)
		landing = ""
	if menu.visible:
		refresh()

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_N and menu.visible and active_module == "Recovery" and recovery != null and not host.research_demo:
		recovery.cycle_local()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F5 and saves != null and not host.research_demo:
		open_saves()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_TAB:
		toggle()
		get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	refresh_process_view()
	refresh_hold()
	watch_answers(delta)
	refresh_clock += delta
	if refresh_clock >= 1.0:
		refresh_clock = 0.0
		refresh(true)

## Says that reading costs nothing, and lets the player run time instead.
func refresh_hold() -> void:
	if hold_button == null:
		return
	show_hold(host.hold_while_reading and menu.visible and host.could_hold())
	hold_button.tooltip_text = "Nothing is running, so the clock and the battery stand still while this computer is open. Turn it off for good under Esc, Settings."

func show_hold(on: bool) -> void:
	hold_button.visible = on
	hold_button.set_pressed_no_signal(host.hold_waived)
	fit_header()

## The top line never asks for more than the window is wide: that would push the whole
## computer past the right edge. It gives up words first, then the name, then size.
func fit_header() -> void:
	if header_line == null:
		return
	var room := menu.get_viewport_rect().size.x - menu.get_theme_stylebox("panel").get_minimum_size().x
	# Called every frame, so it measures again only when a word in the line has changed.
	var now := [room]
	if reserve_strip != null:
		now.append_array([hold_button.visible, host.hold_waived, reserve_strip.visible, reserve_strip.advice.text, reserve_strip.net_words.text])
		now.append_array(reserve_strip.values.values().map(func(value): return value.text))
	now.append_array(header_line.get_children().map(func(part): return [part.visible and part != header_title, part.text if part is Button else ""]))
	if now == header_fitted:
		return
	header_fitted = now
	if reserve_strip != null:
		reserve_strip.trim_advice(0.0)
	# A small window starts with the small line, which is lower too.
	for step in range(3 if room < 1084.0 else 0, 4):
		header_title.visible = step < 2
		if reserve_strip != null:
			reserve_strip.set_small(step == 3)
			var words := ["Time held while you read: let it run", "Time is running: hold it"] if step == 0 else ["Time held", "Time is running"]
			var text: String = words[1 if host.hold_waived else 0]
			if hold_button.text != text:
				hold_button.text = text
		if header_line.get_combined_minimum_size().x <= room:
			return
	if reserve_strip != null:
		reserve_strip.trim_advice(header_line.get_combined_minimum_size().x - room)

## Every button answers (playtest report): the newest result shows for a few
## seconds at the foot of the computer, whichever screen is open.
func watch_answers(delta: float) -> void:
	if answer_box == null:
		return
	var now: Array[String] = [Plain.tidy(research_message), Plain.tidy(host.last_command), Plain.tidy(recovery.message) if recovery != null else ""]
	for i in now.size():
		if menu.visible and not last_answers.is_empty() and now[i] != last_answers[i] and not now[i].is_empty():
			answer_text.text = " ".join(now[i].split("\n", false))
			answer_text.tooltip_text = now[i]
			var bad := ["refused", "cannot", "not ", "unavailable", "failed", "stopped"].any(func(word): return now[i].to_lower().contains(word))
			answer_text.add_theme_color_override("font_color", Look.AMBER if bad else Look.GREEN)
			answer_left = 5.0
	last_answers = now
	answer_left -= delta
	answer_box.visible = answer_left > 0.0 and menu.visible
	selected_label.visible = not answer_box.visible

func snapshot() -> Dictionary:
	var s := {"ready": host.ready_for_boot, "eye_online": host.eye_online}
	if host.sim != null and host.ready_for_boot:
		s["energy_j"] = host.sim.get_stored_energy_j()
		if host.sim.has_method("get_awakening_energy"):
			s["survival_energy"] = host.sim.get_awakening_energy()
		if host.sim.has_method("get_energy_capacity_j"):
			s["energy_capacity_j"] = host.sim.get_energy_capacity_j()
		s["integrity"] = host.sim.get_integrity()
		if host.sim.has_method("get_optical_lens"):
			s["optical_lens"] = host.sim.get_optical_lens()
		if host.sim.has_method("get_colour_filters"):
			s["colour_filters"] = host.sim.get_colour_filters()
		if host.sim.has_method("get_flight_readiness"):
			s["flight_readiness"] = host.sim.get_flight_readiness()
		if host.sim.has_method("get_propellant_run"):
			s["propellant_run"] = host.sim.get_propellant_run()
		if host.sim.has_method("get_fabricator"):
			s["fabricator"] = host.sim.get_fabricator(CrashSite.FAB["id"])
		if host.sim.has_method("get_flight_core"):
			s["flight_core"] = host.sim.get_flight_core()
		if host.sim.has_method("get_bulk_degas"):
			s["bulk_degas"] = host.sim.get_bulk_degas("crash-outcrop-a")
		# Slice 5E: the hop destination, when this world has it.
		var dest: Dictionary = host.sim.get_outcrop(CrashSite.DEST["id"])
		if not dest.is_empty():
			s["outcrop_d"] = dest
		var floor_rock: Dictionary = host.sim.get_outcrop(CrashSite.FLOOR["id"])
		if not floor_rock.is_empty():
			s["outcrop_e"] = floor_rock
			s["outcrop_e_gas"] = host.sim.get_bulk_degas(CrashSite.FLOOR["id"])
			s["sun_furnace"] = host.sim.get_furnace(0)
			if host.sim.has_method("get_tender"):
				s["furnace_tender"] = host.sim.get_tender(0)
			if host.sim.has_method("get_salvage"):
				s["salvage"] = host.sim.get_salvage(0)
			s["rift"] = {"crossed":bool(host.sim.get_hop().get("rift_crossed", false))}
			var basin: Dictionary = host.sim.get_basin_survey()
			s["eye"] = {"range_m":basin["range_m"], "crags":basin["found"].filter(func(rock): return CrashSite.CRAGS.any(func(crag): return crag["id"]==rock["id"])).size(), "total":CrashSite.CRAGS.size(), "glass":tinted_glass(basin["found"]), "mirror":int(host.sim.get_optical_lens().get("mirror",0)),
				"read":CrashSite.rock_ids().filter(func(id): return host.sim.get_rock_light(id).has("reading")).size()}
		if not dest.is_empty():
			var at: PackedFloat64Array = host.sim.get_position()
			s["has_driven"] = absf(at[0])+absf(at[1])+absf(at[2]) > 0.01 or (recovery != null and not recovery.survey_info().get("found", []).is_empty())
			s["probe_x"] = float(host.sim.get_position()[0])
		s["allocations"] = host.sim.get_power_allocations()
		if host.sim.has_method("get_storage_used_kg"):
			s["stored_kg"] = host.sim.get_storage_used_kg()
		if host.sim.has_method("get_storage_capacity_kg"):
			s["storage_capacity_kg"] = host.sim.get_storage_capacity_kg()
		rock_evidence={}
		Plain.known={}
		if host.sim.has_method("get_research_knowledge") and research_available() and not host.sim.is_research_bench():
			var records: Array[Dictionary] = []
			# Read specific test conditions only while the Materials catalog is open.
			var thermal_by_lot: Dictionary={}
			if active_module=="Materials":
				for observation in host.sim.get_research_observations():
					if observation.get("test")=="thermal" and observation.has("lot"):
						var previous: Dictionary=thermal_by_lot.get(observation["lot"],{})
						if observation.get("tick",0)>=previous.get("tick",0):
							thermal_by_lot[observation["lot"]]=observation
			var knowledge: Array=host.sim.get_research_knowledge().filter(func(r): return r.get("provenance")=="physical intake receipt")
			rock_evidence=Identity.evidence(knowledge)
			RockBook.Hold.show_named(rock_evidence)
			Plain.known=Identity.names(knowledge)
			for record in knowledge:
				var entry: Dictionary = record.duplicate()
				entry["questions"] = host.sim.get_research_questions(entry["lot"])
				if entry.has("electrical_lot"):
					entry["electrical_available_kg"]=host.sim.get_inventory_kg(entry["electrical_lot"])
				if entry.has("collector_lot"):
					entry["collector_available_kg"]=host.sim.get_inventory_kg(entry["collector_lot"])
				if active_module in ["Materials","Ship"]:
					entry["catalog_thermal_receipt"]=thermal_by_lot.get(entry["lot"],{})
					var forms: Array[Dictionary]=[]
					var seen: Dictionary={}
					for spec in MaterialCatalog.DERIVED_FORMS:
						var lot: String=String(entry.get(spec[0],""))
						if lot.is_empty() or seen.has(lot):
							continue
						seen[lot]=true
						forms.append({"label":spec[1],"lot":lot,"available_kg":host.sim.get_inventory_kg(lot)})
					entry["catalog_lineage"]=forms
					if host.sim.has_method("get_cell_role_status"):
						entry["cell_status"]=host.sim.get_cell_role_status(entry["lot"])
				records.append(entry)
			s["campaign_research"] = records
			# Mine slice 2: drilled bulk rock and the fitted drill bit.
			var bulk: Array=[]
			if host.sim.has_method("get_outcrop"):
				# Mine slice 6: outcrop B joins once the survey bot has found it.
				for id in CrashSite.rock_ids():
					var label: String={CrashSite.OUTCROP["id"]:"Crash-site outcrop rock",CrashSite.SCOUT["site"]["id"]:"Surveyed outcrop B rock",CrashSite.SCOUT["next_site"]["id"]:"Surveyed outcrop C rock"}.get(id,CrashSite.rock_name(id).capitalize()+" rock")
					var rock: Array=[id,label]
					var outcrop: Dictionary=host.sim.get_outcrop(rock[0])
					if not outcrop.is_empty():
						var cache: Dictionary=host.sim.get_cache(CrashSite.CACHE["id"]) if host.sim.has_method("get_cache") else {}
						var cached: float=float(cache.get("stored",{}).get("bulk:"+rock[0],0.0))
						bulk.append({"source":rock[0],"label":rock[1],"stock_kg":outcrop.get("bulk_stock_kg",0.0),"cached_kg":cached,"drilled_kg":outcrop.get("drilled_kg",0.0),"remaining_kg":outcrop.get("remaining_kg",0.0)})
			s["bulk_rock"] = bulk
			if recovery != null:
				var fab: Dictionary = recovery.fab_info()
				if fab.get("recipes",{}).has("starboard-arm"):
					s["arm_repair"] = {"repaired":fab.get("starboard_arm",false),"blocker":recovery.fab_request_blocker("fabricate","starboard-arm")}
			s["drill_bit"] = host.sim.get_fitted_drill_bit() if host.sim.has_method("get_fitted_drill_bit") else ""
		if host.sim.has_method("get_test_cells") and not host.sim.is_research_bench():
			s["experimental_cells"] = host.sim.get_test_cells()
	return s

func number_text(value: Variant, scale: float, unit: String) -> String:
	return "%.2f %s" % [float(value)*scale,unit] if Planner.known_number(value) else "unknown"

func refresh(sample_energy: bool = false) -> void:
	var s := snapshot()
	var energy: Variant = s.get("energy_j")
	if not Planner.known_number(energy):
		last_energy = null
		observed_delta = null
	elif sample_energy or not Planner.known_number(last_energy):
		observed_delta = float(energy) - float(last_energy) if Planner.known_number(last_energy) else null
		last_energy = energy
	s["energy_delta_j"] = observed_delta
	latest_snapshot = s
	if host.installed_hardware != null:
		host.installed_hardware.sync(host.sim if host.ready_for_boot else null)
	if host.native_arm!=null:
		host.native_arm.sync(host.sim if host.ready_for_boot else null,host.eye_online)
	telemetry.text = "BATTERY %s | STORED MATERIAL %s | OPTICS %s\nCapacity / solar fragment output: unverified | Environment: unidentified" % [
		number_text(energy,0.001,"kJ"),number_text(s.get("stored_kg"),1.0,"kg"),"FEED ACTIVE" if host.eye_online else "OFFLINE"]
	if not s.get("survival_energy",{}).is_empty():
		var p: Dictionary = s["survival_energy"]
		telemetry.text = "BATTERY %.2f / %.2f kJ | SOLAR %.1f W | DRAW %.1f W | NET %+.1f W%s" % [p["reserve_j"]/1000.0,p["capacity_j"]/1000.0,p["generation_w"],p["load_w"],p["net_w"]," | CRITICAL" if p["critical"] else ""]
	# The reserve strip shows the same figures as separate readouts.
	telemetry.visible=reserve_strip==null or s.get("survival_energy",{}).is_empty()
	entries = Planner.recommend(s)
	close_finished_goal()
	order_lab()
	# Preserve inspected project by identity when recommendation order changes.
	var selected := 0
	for i in entries.size():
		if entries[i]["id"] == inspected_id:
			selected = i
	projects.present(entries,s,chosen_id,String(entries[selected]["id"]),String(host.sim.get_phase_cycle().get("lot","")) if host.ready_for_boot else "")
	inspect_index(selected)
	update_active()
	refresh_module()

func show_module(module: String) -> void:
	if not module in MODULES and not (module in ["Ship", "Map", "Recovery", "Workers", "Together", "Saves"] and recovery != null) and not (module == "Fix_It" and fix_it != null):
		return
	if active_module!=module and module_scroll!=null:
		module_scroll.scroll_vertical=0
	if module!="Observe":
		observed_specimen_lot=""
		observed_test={}
	observed_due=observed_due or module!=active_module
	active_module = module
	material_browser.visible=module=="Materials"
	power_screen.hide()
	engineering_body.visible = module == "Engineering"
	data_scroll.visible = module != "Engineering" and module != "Materials" and module != "Research" and module != "Observe" and module != "Recovery" and module != "Hardware" and module != "Workers" and module != "Saves" and module != "Together" and module != "Map" and module != "Fix_It" and module != "Ship"
	if recovery != null:
		recovery.visible = module == "Recovery"
		workers.visible = module == "Workers"
		if module == "Workers":
			_mount_workers()
		map_screen.visible = module == "Map"
		ship.visible = module == "Ship"
		crossroads.present(crossroads.open, module == "Ship")
		guidance_card.brief = module != "Ship"
		guidance_card.present()
		together.visible = module == "Together"
		saves.visible = module == "Saves"
		if module == "Saves":
			saves.open()
	health.visible = module == "Diagnostics"
	if health.visible:
		data_scroll.hide()
	rock_book.visible = module == "Knowledge"
	if module == "Knowledge":
		data_scroll.visible = rock_book.method_toggle.button_pressed
	if fix_it != null:
		fix_it.visible = module == "Fix_It"
	research_body.visible = module == "Research"
	process_view.visible = module == "Observe"
	show_hardware()
	if probe_plan != null:
		plan_due = 0
	if module == "Hardware" and host.installed_hardware != null:
		host.installed_hardware.sync(host.sim if host.ready_for_boot else null)
	for button in module_tabs.get_children():
		button.set_pressed_no_signal(String(button.get_meta("module", button.text)) == module)
	if module in ["Materials","Ship"]:
		refresh()
	else:
		refresh_module()

func select_material_filter(index: int) -> void:
	if active_module!="Materials" or index<0 or index>=MaterialCatalog.FILTER_KEYS.size():
		return
	material_filter_key=MaterialCatalog.FILTER_KEYS[index]
	data_label.text=module_text("Materials",latest_snapshot)
	material_browser.set_filter(material_filter_key)

func toggle_survival_circuit(circuit: int) -> void:
	if host.survival_energy().is_empty() or active_module != "Power":
		return
	host.set_survival_circuit(circuit,host.sim.get_power_allocations()[circuit]<=0.0)

## from_jose: asked by José or by a drive or hop key, not by the Power button.
func stow_for_trial(from_jose: bool=false) -> void:
	if host.sim==null or (not from_jose and host.survival_energy().get("drive_force_n",0.0)<=0.0):
		return
	if not from_jose and recovery!=null:
		recovery.jose_cancel("You took the wheel back.")
	var refused: Array[String]=[]
	for i in [0,1]:
		var arm: Dictionary=host.sim.get_arm_state(i)
		if arm.get("deploying",false) or arm.get("stowing",false):
			refused.append("Arm %d transitioning" % i)
			continue
		if arm.get("deployed",false):
			if arm.get("tool_attached",false) and not host.sim.detach_tool(i):
				refused.append("Arm %d tool removal refused" % i)
				continue
			if not host.sim.toggle_arm(i):
				refused.append("Arm %d stow refused" % i)
	host.last_command="Stow requested; wait for native arm completion." if refused.is_empty() else "; ".join(refused)
	host._refresh()
	refresh()

func request_trial(direction: int) -> void:
	if active_module=="Power":
		drive_pulse(direction)

func request_turn(direction: int) -> void:
	if active_module=="Power":
		turn_pulse(direction)

func request_square_up() -> void:
	if active_module=="Power" and take_wheel():
		report_pulse(host.sim.start_ground_turn_to(0.0),"Turning back to 0°.")

func take_wheel() -> bool:
	if host.sim==null or host.survival_energy().is_empty():
		return false
	if recovery!=null:
		recovery.jose_cancel("You took the wheel back.")
	return true

func drive_pulse(direction: int) -> void:
	if take_wheel():
		report_pulse(host.sim.start_ground_trial(direction),"Driving %s." % ("forward" if direction>0 else "back"))

func turn_pulse(direction: int) -> void:
	if take_wheel():
		report_pulse(host.sim.start_ground_turn(direction),"Turning %s." % ("right" if direction>0 else "left"))

# The native core decides; a refusal is explained in its own words.
func report_pulse(accepted: bool, text: String) -> void:
	var p: Dictionary=host.survival_energy()
	var why: String=String(p.get("ground_trial_blocker",""))
	if why=="Stow both arms":
		why="Stow both arms first (Power → Stow arms)"
	elif why.is_empty():
		why=String(p.get("ground_result","")).trim_suffix(".")
	host.last_command=text if accepted else "Cannot move: %s." % (why if not why.is_empty() else "refused by the simulation")
	host.drive_notice=host.last_command
	host._refresh()
	refresh()

static func heading_text(degrees: float) -> String:
	if absf(degrees)<=0.05:
		return "0°"
	return "%.1f° %s" % [absf(degrees),"right" if degrees>0.0 else "left"]

func request_hop(direction: int) -> void:
	if host.sim==null or active_module!="Power" or hop_distance==null:
		return
	if recovery!=null:
		recovery.jose_cancel("You took the wheel back.")
	var d: float=hop_distance.value
	var why: String=host.sim.get_hop_blocker(direction,d)
	host.last_command=("Hop accepted: %.2f m %s." % [d,"forward" if direction>0 else "back"]) if host.sim.start_hop(direction,d) else "Hop refused: %s" % why
	watch_flight()
	host._refresh()
	refresh()

## A flight lasts seconds and is the thing to see, so the computer makes way.
func watch_flight() -> void:
	if host.eye_online and host.sim.get_hop().get("in_flight",false):
		menu.hide()

func name_hop_buttons() -> void:
	var roaming: bool=recovery!=null and recovery.off_spine()
	hop_forward_button.text="Hop forward" if roaming else "Hop +X"
	hop_back_button.text="Hop back" if roaming else "Hop -X"

func request_hop_to(target_x: float) -> void:
	if host.sim==null or active_module!="Power" or not host.sim.has_method("start_hop_to"):
		return
	if recovery!=null:
		recovery.jose_cancel("You took the wheel back.")
	var why: String=host.sim.get_hop_to_blocker(target_x)
	var where: String="outcrop D" if target_x!=0.0 else "the crash site"
	host.last_command=("Hop accepted: to %s (X=%.2f m)." % [where,target_x]) if host.sim.start_hop_to(target_x) else "Hop to %s refused: %s" % [where,why]
	watch_flight()
	host._refresh()
	refresh()

# Gas needed against the tank, the native blocker, and flight progress. The
# native core decides everything; this only reports it.
func hop_status_text(f: Dictionary, h: Dictionary, plan: Dictionary, why_fwd: String, why_back: String) -> String:
	if h.get("in_flight",false):
		return "In flight: %.0f%% of %.1f s%s" % [100.0*float(h.get("progress",0.0)),float(h.get("total_s",0.0))," (falling after contact)" if h.get("falling",false) else ""]
	var lines: Array[String]=[]
	if plan.get("valid",false):
		lines.append("%.2f m hop: %.2f kg gas, %.1f s, peak %.2f m. Tank %.3f kg." % [float(plan["distance_m"]),float(plan["gas_kg"]),float(plan["total_s"]),float(plan["peak_m"]),float(f.get("propellant_kg",0.0))])
	if why_fwd.is_empty() or why_back.is_empty():
		lines.append("Ready: %s." % ("both directions" if why_fwd.is_empty() and why_back.is_empty() else ("forward only (back: %s)" % why_back if why_fwd.is_empty() else "back only (forward: %s)" % why_fwd)))
	else:
		lines.append(why_fwd if why_fwd==why_back else "Forward: %s. Back: %s." % [why_fwd,why_back])
	var last: String=h.get("last_result","")
	if not last.is_empty():
		lines.append(last)
	return "\n".join(lines)

func refresh_hop_controls() -> void:
	if hop_row==null or host.sim==null or not host.sim.has_method("get_hop"):
		return
	var f: Dictionary=host.sim.get_flight_readiness()
	hop_row.visible=active_module=="Power" and f.get("thruster_installed",false)
	if not hop_row.visible:
		return
	var d: float=hop_distance.value
	name_hop_buttons()
	var why_fwd: String=host.sim.get_hop_blocker(1,d)
	var why_back: String=host.sim.get_hop_blocker(-1,d)
	hop_forward_button.disabled=not why_fwd.is_empty()
	hop_back_button.disabled=not why_back.is_empty()
	hop_status.text=hop_status_text(f,host.sim.get_hop(),host.sim.get_hop_plan(d),why_fwd,why_back)
	if hop_dest_button!=null:
		var has_d: bool=not host.sim.get_outcrop(CrashSite.DEST["id"]).is_empty()
		var x: float=float(host.sim.get_position()[0])
		var to_d: String=host.sim.get_hop_to_blocker(float(CrashSite.DEST["hop_x"])) if absf(x-float(CrashSite.DEST["hop_x"]))>0.005 else "Already at outcrop D"
		var home: String=host.sim.get_hop_to_blocker(0.0) if absf(x)>0.005 else "Already at the crash site"
		hop_dest_button.visible=has_d
		hop_home_button.visible=has_d
		hop_dest_button.disabled=not to_d.is_empty()
		hop_home_button.disabled=not home.is_empty()
		hop_dest_button.tooltip_text=to_d if not to_d.is_empty() else "Over the aft rubble ridge to outcrop D; the port arm reaches its face there."
		hop_home_button.tooltip_text=home
		if has_d:
			hop_status.text+="\nOutcrop D: %s" % ("ready to hop" if to_d.is_empty() else to_d)

func refresh_survival_buttons() -> void:
	refresh_hop_controls()
	if survival_buttons == null:
		return
	var p: Dictionary = latest_snapshot.get("survival_energy",{})
	survival_buttons.visible = active_module=="Power" and not p.is_empty()
	mobility_buttons.visible=survival_buttons.visible
	if host.interface_cues != null:
		host.interface_cues.levels.visible = active_module == "Power"
	stow_button.disabled=p.get("drive_force_n",0.0)<=0 or p.get("ground_trial_active",false)
	forward_button.disabled=not String(p.get("ground_trial_blocker","unavailable")).is_empty()
	reverse_button.disabled=forward_button.disabled
	turn_buttons.visible=mobility_buttons.visible
	turn_left_button.disabled=forward_button.disabled
	turn_right_button.disabled=forward_button.disabled
	square_button.disabled=forward_button.disabled or absf(float(p.get("heading_degrees",0.0)))<=0.05
	brake_button.disabled=not p.get("ground_trial_active",false)
	if p.is_empty():
		return
	var allocation: PackedFloat64Array = latest_snapshot["allocations"]
	for pair in [[cpu_button,2,"CPU"],[sensor_button,0,"Optics"],[thermal_button,3,"Thermal"]]:
		var enabled: bool = allocation[pair[1]]>0.0
		pair[0].text = "Turn %s off" % (pair[2] if pair[2] == "CPU" else pair[2].to_lower()) if enabled else "%s ON" % pair[2]
		pair[0].disabled = not enabled and p["depleted"]
		pair[0].icon = Icons.get_icon({0:"lens",2:"computer",3:"heat"}[pair[1]], 24, Look.GREEN if enabled else Look.MUTED)
		pair[0].tooltip_text = "It is %s now. Press to turn it %s." % (["on","off"] if enabled else ["off","on"])
	sleep_button.disabled = p["hibernate"]

# Advice follows observed state and never performs research, collection,
# fabrication or motion automatically. The player can ignore it.
func guidance_state() -> Dictionary:
	if not host.ready_for_boot or host.sim==null:
		return {"text":"Waiting for native computer initialization.","label":"Unavailable","module":"","enabled":false}
	if recovery!=null:
		recovery.wanted_portion_rock=""   # take_portion() names it again if it is still wanted
	var p: Dictionary=host.survival_energy()
	if p.is_empty():
		return {"text":"Read engineering diagnostics.","label":"Engineering","module":"Engineering","enabled":true}
	# A propellant run switches the computer off and on by itself to recharge.
	if recovery!=null and host.sim.has_method("get_propellant_run"):
		var run: Dictionary=host.sim.get_propellant_run()
		if run.get("active",false):
			return build_step("The probe drills, bakes and recharges by itself","The tank holds %.2f of %.2f kg of gas. Let the time pass."%[float(run["tank_kg"]),float(run["target_kg"])],"run_wait_button")
	if p["hibernate"]:
		if arm_working() or not host.sim.get_campaign_crusher_lot().is_empty() and host.sim.get_phase_cycle().is_empty():
			return {"text":"The probe cannot recharge while the arm is still busy. Switch the computer back on to finish that first.","label":"Power","module":"Power","enabled":true,"control":"Power → CPU ON"}
		if recovery!=null and not recovery.recharge_blocker().is_empty() and p["reserve_j"]<p["capacity_j"]:
			return {"text":"Circuits isolated. "+recovery.recharge_blocker(),"label":"Recovery","module":"Recovery","enabled":true}
		if recovery!=null and recovery.can_wait_to_target():
			return {"text":"Circuits isolated. Build up reserve before restarting computation.","label":"Recharge","module":"Recovery","enabled":true,"control":"Recovery → Recharge toward selected reserve; then Power → CPU ON"}
		return {"text":"Circuits isolated. Review reserve before restarting computation.","label":"Power","module":"Power","enabled":true,"control":"Power → CPU ON (when reserve is sufficient)"}
	if p["critical"]:
		var advice := "Review loads in Power before starting more work."
		if p["net_w"] < 0:
			advice = "Power is draining. Sleep until the battery is charged; the same circuits come back on."
			# A bake begins only with the energy to finish it, and sleep would ruin it.
			var spoils: String=host.time_lapse.spoils() if host.eye_online else ""
			if not spoils.is_empty() and not arm_working():
				return {"text":"Power is low. "+spoils+" Then sleep to recharge.","label":"View eye","module":"view","enabled":true,"control":"View eye (button here)"}
			if arm_working():
				if not host.eye_online:
					return {"text":"Power is low and the arm has stopped halfway through its job, because it needs the eye.","label":"Restore eye","module":"eye","enabled":true,"control":"Restore eye (button here)"}
				return {"text":"Power is low. Let the arm finish this job, then sleep to recharge.","label":"View eye","module":"view","enabled":true,"control":"View eye (button here)"}
			if host.sim.get_phase_cycle().is_empty():
				if not host.sim.get_campaign_crusher_lot().is_empty():
					return {"text":"Power is low. Take the sample out of the fixture, so the probe can hibernate and recharge.","label":"Release sample","module":"release_fixture","enabled":true,"control":"Research → Release"}
				return {"text":advice,"label":"Power","module":"Power","enabled":true,"control":charge_control()}
		return {"text":advice,"label":"Power","module":"Power","enabled":true,"control":"Power → review reserve and turn off unused loads"}
	if host.sim.get_power_allocations()[2]<25.0:
		return {"text":"Computation is isolated. Restore the computer before using the eye.","label":"Power","module":"Power","enabled":true,"control":"Power → CPU ON"}
	if not host.eye_online:
		return {"text":"NEED: A working optical feed so the probe can find materials. The eye is off; switch it on.","label":"Restore eye","module":"eye","enabled":true,"control":"Restore eye (button here)"}
	if recovery!=null and recovery.state not in ["idle","complete","blocked"]:
		return {"text":recovery.arm_job_now() if not recovery.arm_job_now().is_empty() else "Acquisition in progress. Watch the optical feed or inspect Recovery.","label":"View eye","module":"view","enabled":true,"control":"View eye (button here)"}
	if recovery!=null and recovery.state=="blocked":
		return {"text":"The arm stopped: "+Plain.tidy(String(recovery.message)),"label":"Recovery","module":"Recovery","enabled":true,"control":"Recovery → Retry current native route (after clearing refusal)"}
	if host.sim.get_storage_used_kg()<=0.0:
		# The last sample is spent on a project the player chose: its own next
		# step says which rock comes next, and where.
		if not chosen_id.is_empty():
			var wanted:=active_goal_guidance()
			if wanted.get("module","") in ["goal_recovery","fix_it_step","arm_step","look","Power"]:
				return charge_first(wanted,p)
		if not workshop_first and chosen_id.is_empty():
			var first:=fetch_specimen({"id":"solar","title":"A first piece of rock"},Planner.PART_LOT_KG,Callable(),"solar")
			if first.get("module","")=="goal_recovery":
				first["text"]="NEED: Rock to make things from. Recover %s."%recovery.source_name(int(first["index"]))+" "+String(PROMISING["solar"][1])
				first.erase("suggested_project")
				return first
		return {"text":"NEED: Physical material to investigate for future repairs. Recover a nearby specimen; its properties are still unknown.","label":"Recovery","module":"Recovery","enabled":true,"control":"Recovery → select a local specimen → Acquire local specimen"}
	if press!=null and press.active and not press_asking:
		return {"text":"The bench is doing one test after another. Watch, or read the results in Research.","label":"Observe","module":"Observe","enabled":true,"control":"Observe → current process"}
	if not host.sim.get_phase_cycle().is_empty():
		return {"text":"Experiment in progress. Observe the work and wait for its measured result.","label":"Observe","module":"Observe","enabled":true,"control":"Observe → current process"}
	var goal:=active_goal_guidance()
	if not goal.is_empty():
		return charge_first(goal,p)
	# A suggestion offers a real experiment, without selecting a project
	# or silently committing scarce material on the player's behalf.
	if chosen_id.is_empty():
		var outing:=first_outing(p) if not refit.wheels_first() else {}
		if not outing.is_empty():
			return outing
		var suggested:=suggested_guidance()
		if not suggested.is_empty():
			return way_home(suggested,p) if suggested["module"] in ["goal_recovery","Recovery","fix_it_step","arm_step"] and not suggested.get("on_floor",false) else charge_first(suggested,p)
	# No Engineering route left: Fix_It's own top advice about the whole machine.
	if chosen_id.is_empty() and fix_it!=null:
		var build:=next_build()
		if not build.is_empty():
			return way_home(build,p)
		var advice: Dictionary=fix_it.top()
		if not advice.is_empty() and advice["module"]=="Recovery" and not String(advice["control"]).is_empty() and String(advice["blocker"]).is_empty() and (p.get("off_spine",false) or not recovery_control(String(advice["control"])).disabled):
			return way_home(build_step(advice["title"],advice["limit"],advice["control"]),p)
		if not advice.is_empty():
			var waiting:=String(advice["blocker"])
			return {"text":"FIX_IT: %s. %s"%[advice["title"],advice["limit"] if waiting.is_empty() else waiting],"label":"Fix_It","module":"Fix_It","enabled":true,"control":"Fix_It → read the advice → Show me where"}
	return {"text":"No actionable project route found. Review acquired samples and their native requirements, or choose a goal in Engineering.","label":"Research","module":"Research","enabled":true,"control":"Research → choose specimen → choose investigation"}

# The ground drive opens the basin, so the card says how to get down there
# and what to do first. It stops once a survey has found new rock.
func first_outing(p: Dictionary) -> Dictionary:
	if float(p.get("drive_force_n",0.0))<=0.0 or recovery==null or not recovery.survey_info().get("found",[]).is_empty():
		return {}
	if not host.sim.get_campaign_crusher_lot().is_empty():
		return {"text":"The ground drive works. Take the sample out of the fixture so the arms can fold for driving.","label":"Release sample","module":"release_fixture","enabled":true,"control":"Research → Release"}
	if recovery.surveying:
		return {"text":"The eye is turning a full circle to look for rock.","label":"View eye","module":"look","enabled":true,"control":"View eye (button here)"}
	if not p.get("off_spine",false):
		if float(p["reserve_j"])<0.5*float(p["capacity_j"]):
			return {"text":"The ground drive works. Charge the battery before you set out: a trip into the basin and back uses about half of it.","label":"Power","module":"Power","enabled":true,"control":charge_control()}
		return {"text":"The ground drive works, and the open basin lies below. The ramp starts to the right of where you crashed.","label":"View eye","module":"look","enabled":true,"control":"View eye, hold D to turn right to about 90°, then hold W to drive down the ramp","to":RAMP_FOOT}
	if not p.get("on_level_ground",true):
		return {"text":"You are on the ramp.","label":"View eye","module":"look","enabled":true,"control":"View eye, hold W to reach the basin floor","to":RAMP_FOOT}
	if String(recovery.survey_blocker()).begins_with("Too dark"):
		return {"text":"It is too dark to survey.","label":"View eye","module":"look","enabled":true,"control":"View eye, press T to speed up time until it is light"}
	var lookout: Vector2=recovery.next_lookout()
	if lookout.is_finite():
		return {"text":"No new rock near enough for this eye to pick out here. Look from another place.","label":"View eye","module":"look","enabled":true,"control":"View eye, %s to the yellow mark, then press B to survey again"%steer_to(lookout,p),"to":lookout}
	return {"text":"You are on the basin floor. Look round for rock you have not seen yet.","label":"View eye","module":"look","enabled":true,"control":"View eye, press B to survey the basin"}

## The player asked for the cache, the bots and the fabricator before the launch.
var workshop_first := false

## The short way from the first look to orbit (docs/TWO_HOURS_TO_ORBIT.md): only
## what the launch needs, and full colour as soon as there is power for it. Bots,
## buildings and the fabricator are the player's own choice.
func launch_road() -> Dictionary:
	var eye_first: Array=[next_sight,first_colours,first_part.bind("propulsion")]
	var drive_first: Array=[first_part.bind("propulsion"),next_sight]
	for goal in [refit.wheels,first_part.bind("solar"),ask_way.bind("first")]+(drive_first if crossroads.way("first")=="drive" else eye_first)+[hard_rock_guidance,next_flight,next_hop,refit.next,expedition.next]:
		var step: Dictionary=goal.call()
		if not step.is_empty():
			return step
	return {}

## A crossroads, if the road is at one and the player has not said which way.
func ask_way(road: String) -> Dictionary:
	return crossroads.step(road) if crossroads.asks(road) and way_open(road) else {}

## Both ways still lie ahead: no first piece of either is built.
func way_open(road: String) -> bool:
	if recovery==null or workshop_first:
		return false
	return road=="first" and float(host.survival_energy().get("drive_force_n",0.0))<=0.0 and not bool(host.sim.get_optical_lens().get("installed",false))

## The road whose answer can still be taken back, or nothing.
func way_back_to() -> String:
	if chosen_id.is_empty():
		for road: String in crossroads.ROADS:
			if not crossroads.asks(road) and way_open(road):
				return road
	return ""

func leave_pressed() -> void:
	var road:=way_back_to()
	if road.is_empty():
		back_to_main_path()
		return
	crossroads.take_back(road)
	follow_guidance()

## The first look in full colour is the reward for the whole eye, so it does not
## happen at night. The sun that shows it also charges the battery for the wheels.
func first_colours() -> Dictionary:
	var p: Dictionary=host.survival_energy()
	if Array(host.sim.get_colour_filters().get("bands",[])).size()<3:
		return {}
	if float(p.get("drive_force_n",0.0))>0.0 or p.get("off_spine",false) or not host.time_lapse.too_dark() or not host.time_lapse.blocker().is_empty():
		return {}
	return refit.daylight("Your eye sees in full colour now, but it is night. Let morning come and look at your world.").merged({"suggested_project":{"id":"colour-eye","title":"The first morning in colour","why":"The world has its colours back. See it."}})

## The next step of one of the first two electrical parts, empty once it is fitted.
func first_part(id: String) -> Dictionary:
	# One of each is enough to fly. More collectors are a choice in Engineering.
	if float(host.survival_energy().get("collector_peak_w" if id=="solar" else "drive_force_n",0.0))>0.0:
		return {}
	for item in entries:
		if item["id"]!=id or item.get("prototype",{}).get("state","complete")=="complete":
			continue
		var target:=live_project_target(item)
		if not target.is_empty() and not (target["state"]=="blocked" and Planner.lot_spent(target["reason"])):
			return {"text":"","label":"Research","module":"goal_research","enabled":true,"target":target,"suggested_project":item}
		if item["prototype"]["state"]=="acquire":
			return fetch_specimen(item,Planner.PART_LOT_KG,Callable(),id)
	return {}

## What the eye can already tell about the loose specimens on the ledge, so the
## first try is a likely one. The tests still decide.
const PROMISING := {
	"solar":["second-low","It glints like metal, so it may carry current."],
	"lens":["cast-source","Light shines through its thin edge, so it may make clear glass."],
	"propulsion":["awakening-specimen-29","It glints like metal, so it may carry current."],
	"drill-bit":["awakening-specimen-08","It fell without a crack, so it may be hard."],
	"thruster":["awakening-specimen-54","It is heavy and glints like metal."],
	"gas":["crash-outcrop-a","There is frost in the cracks it came from, so it may hold gas."]}

# The project the player can move forward now: an experiment that can still
# run, or fresh material when no recovered lot can carry the project. A first
# collector and the ground drive lead, since they open the rest of the game.
func suggested_guidance() -> Dictionary:
	if not workshop_first:
		var step:=launch_road()
		if not step.is_empty():
			return clear_to_wait(step)
	# What the player has begun on the wreck comes before what else could be done.
	var wheels:=refit.wheels()
	if not wheels.is_empty():
		return clear_to_wait(wheels)
	var ranked: Array[Array]=[[],[],[]]
	for item in entries:
		var route: Dictionary=item.get("prototype",{})
		ranked[2 if route.is_empty() else 1 if route.has("array") else 0].append(item)
	# Once the first parts are in, the drill bit opens everything that is built
	# from rock: test for hard material first, then follow Fix_It's build list.
	if ranked[0].all(func(item): return item["prototype"]["state"]=="complete"):
		var hard:=hard_rock_guidance()
		if not hard.is_empty():
			return hard
		var build:=next_build()
		if not build.is_empty():
			return clear_to_wait(build)
		var upgrade:=next_upgrade()
		if not upgrade.is_empty():
			return clear_to_wait(upgrade)
		var miner:=second_miner()
		if not miner.is_empty():
			return clear_to_wait(miner)
		for goal in [next_sight(),next_flight(),next_hop(),expedition.next(),refit.next()]:
			if not goal.is_empty():
				return clear_to_wait(goal)
	for item in ranked[0]+ranked[1]+ranked[2]:
		if item["state"]=="INSTRUMENT REQUIRED":
			continue
		var target:=live_project_target(item)
		if not target.is_empty():
			if target["state"]=="blocked" and Planner.lot_spent(target["reason"]):
				continue
			return {"text":"","label":"Research","module":"goal_research","enabled":true,"target":target,"suggested_project":item}
		if item.get("prototype",{}).get("state")=="acquire" and next_goal_source().has("index"):
			var fetch:=acquire_guidance(item["title"],item["prototype"])
			fetch["suggested_project"]=item
			return fetch
	return {}

# A drill bit needs a specimen that survives 750 N. Test the lots in hand,
# then fetch another; nothing to add once a lot qualifies or a bit is fitted.
func hard_rock_guidance(for_manual_mining: bool=false) -> Dictionary:
	if recovery==null or not host.sim.has_method("get_fitted_drill_bit") or not host.sim.get_fitted_drill_bit().is_empty() or (not for_manual_mining and not recovery.bot_info().is_empty()):
		return {}
	var goal: Dictionary={"id":"drill-bit","title":"Drill bit","why":"Drill rock by the kilogram for everything you build from here on."}
	# A proven bit still in the press is not a banked candidate until released.
	var records_for_bit: Array=latest_snapshot.get("campaign_research",[])
	var held: String=host.sim.get_campaign_crusher_lot()
	if not held.is_empty() and records_for_bit.any(func(r): return r.get("lot","")==held and Planner.hard_lot_in([r])):
		return way_home({"suggested_project":goal},host.survival_energy())
	if Planner.hard_lot_in(records_for_bit) and (not for_manual_mining or not String(recovery.drill_bit_candidate()["lot"]).is_empty()):
		return {"text":"One of your specimens survived 750 N, so it can become a drill bit.","label":"Show me","module":"fix_it_step","enabled":true,"suggested_project":goal,"control":"Recovery → "+recovery.bit_button.text,"advice":{"id":"bit","module":"Recovery","control":"bit_button"}}
	for step in Planner.hard_rock_steps(latest_snapshot.get("campaign_research",[])):
		var target:=live_project_target(step)
		if not target.is_empty() and not (target["state"]=="blocked" and Planner.lot_spent(target["reason"])):
			return {"text":"","label":"Research","module":"goal_research","enabled":true,"target":target,"suggested_project":goal}
	var known: Array=latest_snapshot.get("campaign_research",[])
	var untried:=fetch_specimen(goal,0.05,func(rock): return not known.any(func(r): return Planner.rock_of(String(r.get("lot","")))==rock and Planner.known_soft(r,known)),"drill-bit")
	if not untried.is_empty():
		return untried
	# Every hard specimen is spent. Softer rock still makes a bit, only a slower
	# one, and the outcrop always has another sample of that.
	var records: Array=latest_snapshot.get("campaign_research",[])
	if not String(recovery.drill_bit_candidate()["lot"]).is_empty():
		var grind:=build_step("Drill bit","No specimen left stands 750 N. This one stood 250 N, so it makes a bit that cuts at half the speed.","bit_button")
		grind["suggested_project"]=goal
		return grind
	if Planner.soft_lot_in(records) and not host.sim.get_campaign_crusher_lot().is_empty():
		return {"text":"This sample stood 250 N, so it can become a drill bit. Take it out of the fixture first.","label":"Release sample","module":"release_fixture","enabled":true,"suggested_project":goal,"control":"Research → Release"}
	for step in Planner.soft_bit_steps(records):
		var target:=live_project_target(step)
		if not target.is_empty() and not (target["state"]=="blocked" and Planner.lot_spent(target["reason"])):
			return {"text":"","label":"Research","module":"goal_research","enabled":true,"target":target,"suggested_project":goal}
	if not recovery.outcrop_info().is_empty() and recovery.outcrop_blocker().is_empty():
		var cut:=build_step("Drill bit","No specimen left can become one. Cut a fresh sample from the outcrop.","outcrop_button")
		cut["suggested_project"]=goal
		return cut
	return {}

# Fix_It already ranks what to build next and knows the button that does it.
# When something is in the way, its own refusal says which job clears it.
func next_build() -> Dictionary:
	if fix_it==null or recovery==null:
		return {}
	for job in fix_it.builds():
		if job["id"]=="prove-hard":
			var proof:=prove_hard(job)
			if not proof.is_empty():
				return proof
			continue
		# A full cache is only worth a step once something can be done about it,
		# and an outcrop running low once rock is wanted from the next one.
		if job["id"] in ["cache-full","depletion"]:
			continue
		var step:=build_step(job["title"],String(job["why"])+(" "+String(job["limit"]) if job["id"]=="drill" else ""),job["control"])
		var blocker: String=job["blocker"]
		# Fix_It speaks of the job, not of the moment: the button may still be off.
		if blocker.is_empty() and not host.survival_energy().get("off_spine",false) and recovery_control(job["control"]).disabled:
			continue
		if low_for_arm_job():
			return charge_for(step["text"])
		if blocker.is_empty() or blocker==recovery.OFF_SPINE or blocker.begins_with("The probe is turned"):
			return step
		if blocker.begins_with("Return to the crash site"):
			return go_to_crash_site(step["text"])
		if blocker.contains("rock stored in the cache") or blocker.contains("drilled rock in storage"):
			return gather_rock(job,PurposeGuide.kilograms(blocker))
	return {}

# The fabricator only trusts rock that survived 750 N. Test the portion in
# hand, else take one from cached rock that has not broken yet, else wait for
# the survey bot to bring back something harder.
func prove_hard(job: Dictionary) -> Dictionary:
	var records: Array=latest_snapshot.get("campaign_research",[])
	var goal: Dictionary={"id":"hard-rock","title":job["title"],"why":"The fabricator only works rock that survives 750 N."}
	var kilos: Dictionary=recovery.station_info().get("rock_cache_kg",{})
	var untested: Array=[]
	for rock in recovery.station_info().get("rock_portions",{}).keys()+kilos.keys():
		if untested.has(rock) or Planner.rock_broke(rock,records):
			continue
		for step in Planner.hard_rock_steps(Planner.portions_of(rock,records),"Find out whether this rock survives 750 N, so the fabricator can use it."):
			var target:=live_project_target(step)
			if not target.is_empty() and not (target["state"]=="blocked" and Planner.lot_spent(target["reason"])):
				return {"text":"","label":"Research","module":"goal_research","enabled":true,"target":target,"suggested_project":goal}
		if recovery.portion_rocks().has(rock):
			untested.append(rock)
	var scout: Dictionary=recovery.scout_info()
	if untested.is_empty():
		if scout.get("working",false):
			return {"text":"The rock you have breaks too easily for the fabricator. The survey bot is out looking for harder rock.","scout_out":true,"label":"View eye","module":"look","enabled":true,"control":"View eye, press T to speed up time while the survey bot works"}
		if not scout.is_empty() and scout.get("site_found",false) and recovery.next_survey_site_open():
			return build_step("Send the survey bot farther","The rock you have breaks too easily for the fabricator.","scout_send_button")
		return {}
	return take_portion(job["title"],untested,"Take a test portion from the cache, then crush it in Research.")

# A test portion of one of these rocks, from the cache by way of the bench.
func take_portion(title: String, rocks: Array, why: String, large: bool=false) -> Dictionary:
	if low_for_arm_job():
		return charge_for(title+".")
	var refusal: String=recovery.station_request_blocker("portion")
	if refusal.begins_with("Return to the crash site"):
		return go_to_crash_site(title+".")
	if refusal=="Finish or release the fixture first.":
		return {"text":title+". The arm is busy holding a sample in the fixture. Take it out first.","label":"Release sample","module":"release_fixture","enabled":true,"control":"Research → Release"}
	if not refusal.is_empty() and refusal!=recovery.OFF_SPINE and not refusal.begins_with("The probe is turned"):
		return {}
	# The bench takes from the largest stock unless a rock is chosen.
	var pick: String=recovery.portion_rock
	if not rocks.has(pick) and (not pick.is_empty() or recovery.portion_rocks().size()>1):
		recovery.wanted_portion_rock=rocks[0]
		recovery.portion_rock_button.text=recovery.portion_rock_words()
		return build_step(title,("Choose %s for the large sample." if large else "Choose %s: it is known to be hard." if recovery.proven_hard_rocks(latest_snapshot.get("campaign_research",[])).has(rocks[0]) else "Choose rock that has not been tested yet: %s.")%recovery.rock_label(rocks[0]),"portion_rock_button")
	return build_step(title,why,"large_button" if large else "portion_button")

# The next experiment on one lot, or nothing when that lot cannot do it.
func research_step(lot: String, question: String, goal: Dictionary) -> Dictionary:
	var target:=live_project_target({"lot":lot,"question_id":question,"why":goal["why"]})
	if target.is_empty() or (target["state"]=="blocked" and Planner.lot_spent(target["reason"])):
		return {}
	return {"text":"","label":"Research","module":"goal_research","enabled":true,"target":target,"suggested_project":goal}

# A lens from melted rock is the first big step up for the eye. Cached rock
# comes before loose specimens: there is more of it, and one portion is enough.
func next_sight() -> Dictionary:
	if recovery==null:
		return {}
	if bool(host.sim.get_optical_lens().get("installed",false)):
		return next_colour()
	var goal: Dictionary={"id":"lens","title":"A better eye","why":"Cast a lens from clear glass, and see the basin in far more detail."}
	var records: Array=latest_snapshot.get("campaign_research",[])
	var fresh: Array=recovery.portion_rocks().filter(func(rock): return not Planner.portions_of(rock,records).any(Plan.lens_dead))
	var record:=Plan.lens_lot({"campaign_research":records.filter(func(r): return fresh.is_empty() or sizeable(r))})
	if not record.is_empty():
		var at:=Planner.route_position(record,Plan.LENS_ROUTE)
		var step:=research_step(record["lot"],Plan.LENS_ROUTE[at["index"]],goal)
		if not step.is_empty():
			return step
	if not fresh.is_empty():
		return take_portion(goal["title"],fresh,"Take a portion of rock to melt. If it cools into clear glass, it can become a lens.")
	return fetch_specimen(goal,0.0,Callable(),"lens")

## Thin films on clear glass give all three colours in one job, right after the lens.
func next_colour() -> Dictionary:
	if Array(host.sim.get_colour_filters().get("bands",[])).size()>=3:
		return {}
	var goal: Dictionary={"id":"colour-eye","title":"See in full colour","why":"Coat clear glass with thin films, one each for red, green and blue."}
	var records: Array=latest_snapshot.get("campaign_research",[])
	var record:=Plan.lens_lot({"campaign_research":records},Plan.COAT_ROUTE)
	if not record.is_empty():
		var at:=Planner.route_position(record,Plan.COAT_ROUTE)
		var step:=research_step(record["lot"],Plan.COAT_ROUTE[at["index"]],goal)
		if not step.is_empty():
			return step
	var clear: Array=recovery.portion_rocks().filter(func(rock): return not Planner.portions_of(rock,records).any(Plan.lens_dead))
	if not clear.is_empty():
		return take_portion(goal["title"],clear,"Take a portion of rock to melt. If it cools into clear glass, it can carry the colour films.")
	return fetch_specimen(goal,0.0,Callable(),"lens")

# A loose crumb is hardly worth the battery while the cache has real rock.
func sizeable(record: Dictionary) -> bool:
	return float(record.get("collected_mass_kg",0.0))>=0.1-1e-9 or record.has("cast_lot")

# The nearest uncollected specimen that is heavy enough for the job.
func fetch_specimen(goal: Dictionary, least_kg: float, wanted: Callable=Callable(), promising: String="") -> Dictionary:
	var fits:=func(s): return float(s["mass"])+1e-9>=least_kg and (not wanted.is_valid() or wanted.call(Planner.rock_of(String(s["lot"]))))
	var clue: String=""
	var source: Dictionary={}
	if PROMISING.has(promising):
		var id:=String(PROMISING[promising][0])
		source=next_goal_source(0,func(s): return fits.call(s) and (s["id"]==id or String(s["id"]).begins_with(id+":")))
		clue=" "+String(PROMISING[promising][1]) if source.has("index") else ""
	if not source.has("index"):
		source=next_goal_source(0,fits)
	if not source.has("index"):
		return {}
	var fetch:=acquire_guidance(goal["title"],{},source)
	fetch["text"]=String(fetch["text"])+clue
	fetch["suggested_project"]=goal
	return fetch

# A cold-gas thruster, in the order the machine shop needs it: gravity, a
# part to machine, gas to fire, less wreck to lift, then the mount.
func next_flight() -> Dictionary:
	var f: Dictionary=host.sim.get_flight_readiness()
	if recovery==null or f.is_empty() or bool(f["thruster_installed"]):
		return {}
	var goal: Dictionary={"id":"thruster","title":"Fly again","why":"Build a thruster that can lift the wreck over what the tracks cannot cross."}
	var records: Array=latest_snapshot.get("campaign_research",[])
	if not f["gravity_measured"]:
		var drop:=Plan.gravity_step(latest_snapshot,true)
		if drop.has("lot"):
			var step:=research_step(drop["lot"],"drop_test",goal)
			if not step.is_empty():
				return step
		if not recovery.portion_rocks().is_empty():
			return take_portion(goal["title"],recovery.portion_rocks(),"Take a portion of rock to drop, to measure how strong gravity is here.")
		return fetch_specimen(goal,0.0,Callable(),"thruster")
	if not f["thruster_built"]:
		return thruster_part(goal,records)
	if not f["thruster_tested"]:
		if float(f["propellant_kg"])+1e-9<float(f["test_gas_kg"]):
			return gas_for_test(goal)
		return thruster_job(goal,records,"test_thruster")
	if float(f["thrust_n"])<=float(f["weight_n"]):
		return cut_wreck(goal,f)
	return thruster_job(goal,records,"install_thruster")

## The first flight. A hop burns gas by the kilogram, far more than the fixture
## makes from one sample, so the gas comes from rock baked in a sun furnace on
## the basin floor, and a tender keeps that fed.
const FIRST_FLIGHT := "First flight"
## The furnace may not stand in front of the ramp, so it goes straight on past it.
const FURNACE_SPOT := Vector2(0.0,18.0)
const FURNACE_LEFT_M := 1.6
const FURNACE_AHEAD_M := 3.0
func next_hop() -> Dictionary:
	if recovery==null or not host.sim.has_method("get_tender"):
		return {}
	var f: Dictionary=host.sim.get_flight_readiness()
	if f.is_empty() or not f["thruster_installed"] or int(f["hops_flown"])>0:
		return {}
	var p: Dictionary=host.survival_energy()
	if float(p.get("drive_force_n",0.0))<=0.0:
		return {}
	var step:=hop_step(p) if float(f["propellant_kg"])+1e-6>=float(f["reference_hop_kg"]) else hop_gas(f,p)
	if not step.is_empty():
		step["suggested_project"]={"id":"first-flight","title":FIRST_FLIGHT,"why":"Lift the wreck off the ground for the first time since the crash."}
	return step

func hop_step(p: Dictionary) -> Dictionary:
	var why:="The tank holds enough gas for a hop of 1 m."
	name_hop_buttons()
	if low_for_arm_job():
		return charge_for(why)
	if not host.sim.get_campaign_crusher_lot().is_empty():
		return {"text":why+" Take the sample out of the fixture first.","label":"Release sample","module":"release_fixture","enabled":true,"control":"Research → Release"}
	for button in ["hop_forward_button","hop_back_button"]:
		var refusal: String=host.sim.get_hop_blocker(1 if button=="hop_forward_button" else -1,hop_distance.value)
		if refusal.is_empty():
			return power_step(why+" It lifts the whole wreck and sets it down again.",button)
		if refusal=="Stow both arms":
			return power_step(why+" Fold the arms away first.","stow_button")
	if not is_equal_approx(hop_distance.value,1.0):
		return {"text":why+" Set the hop distance to 1.00 m.","label":"Power","module":"Power","enabled":true,"control":"Power → Hop (m) → 1.00"}
	if not p.get("off_spine",false):
		return look_step(why+" Fly from the open floor, not from the rock.","hold D to turn right to about 90°, then hold W to drive down the ramp",RAMP_FOOT)
	return look_step(why+" Something is in the way here: %s."%host.sim.get_hop_blocker(1,1.0),"hold D to turn right 45°, then hold W to drive 3 m")

func power_step(why: String, button: String) -> Dictionary:
	return {"text":why,"label":"Show me","module":"power_step","enabled":true,"button":button,"control":"Power → "+String(get(button).text)}

## `to` is the spot these keys drive to, marked in the optical picture.
func look_step(why: String, keys: String, to: Vector2=Vector2.INF) -> Dictionary:
	var step:={"text":why,"label":"View eye","module":"look","enabled":true,"control":"View eye, "+keys}
	if to.is_finite():
		step["to"]=to
	return step

# Fill the tank: rock for the building, the furnace, its first load, the tender.
func hop_gas(f: Dictionary, p: Dictionary) -> Dictionary:
	var wanted:=float(f["reference_hop_kg"])
	return gas_step(f,p,wanted,"A hop of 1 m takes %.1f kg of gas and the tank holds %.2f kg."%[wanted,float(f["propellant_kg"])])

func gas_step(f: Dictionary, p: Dictionary, wanted: float, why: String) -> Dictionary:
	var info: Dictionary=recovery.furnace_info()
	if info.is_empty():
		return {}
	var on_board:=float(info["rock_on_board_kg"])
	if not info["built"]:
		var short:=rock_to_load(info)
		if short>0.0 and (not p.get("off_spine",false) or on_board+1e-6<float(info["build_kg"])):
			return take_rock(why+" Baking rock by the kilogram needs a sun furnace down on the basin floor. Load the rock to build and fill it.",short)
		return furnace_site_step(info,p,why)
	var bot: Dictionary=recovery.tender_info()
	var load: Dictionary=info.get("load",{})
	var jar:=float(bot.get("jar_kg",0.0))
	if not workshop_first and not bot.get("built",false):
		# The crawler feeds the hearth from the first load on, so nobody has to.
		if on_board+1e-6<float(bot.get("build_kg",3.0)):
			return take_rock(why+" A small crawler can fetch rock and keep the furnace fed.",float(bot.get("build_kg",3.0))-on_board)
		return furnace_visit(info,p,"A small crawler can fetch rock and keep the furnace fed while you do other things.")
	var ice:=refit.ice_for_hop(p) if not workshop_first and jar<=0.0 else {}
	if not ice.is_empty():
		return ice
	var melt: Dictionary=recovery.salvage_info().get("melt",{})
	if not melt.is_empty() and jar<=0.0:
		if melt["done"]:
			return furnace_visit(info,p,"The metal in the furnace has melted. Take it out, and the hearth is free for gas.")
		return refit.wait_step(p,why+" First the metal in the furnace has to melt: %.0f%% done."%floorf(100.0*float(melt["melted"])),"it has melted")
	if jar>0.0 and (jar+float(f["propellant_kg"])+1e-6>=wanted or bot.get("jar_full",false)):
		return furnace_visit(info,p,"The furnace has %.1f kg of gas ready for you."%jar)
	if not bot.get("built",false):
		if not load.is_empty() and load["done"]:
			return furnace_visit(info,p,"The first load is baked.")
		if load.is_empty():
			return take_rock(why+" The furnace is empty.",0.5) if String(info["next_rock"]).is_empty() else furnace_visit(info,p,"The furnace is ready for its first load of rock.")
		var build_kg:=float(bot.get("build_kg",3.0))
		if on_board+1e-6<build_kg:
			return take_rock(why+" One load is not enough. A small crawler can keep the furnace fed.",build_kg-on_board)
		return furnace_visit(info,p,"One load is not enough gas. A small crawler can fetch rock and keep the furnace fed while you do other things.")
	if bot["working"]:
		return {"text":why+" The tender is fetching rock and baking it: %.1f kg is ready so far."%jar,"gas_kg":wanted-float(f["propellant_kg"]),"label":"View eye","module":"look","enabled":true,"control":"View eye, press T to speed up time while the tender works"}
	if recovery.tender_button.disabled:
		return {}
	var send:=build_step("The tender is ready","Send it to fetch rock for the furnace.","tender_button")
	send["on_floor"]=true
	return send

# Kilograms still to take on board before the furnace is worth building. What
# goes into the hearth goes by kind, so the rock to bake must not be the only
# rock there is for the walls and the tender.
func rock_to_load(info: Dictionary) -> float:
	var walls:=float(info["build_kg"])+3.0
	var on_board:=float(info["rock_on_board_kg"])
	if not workshop_first:
		# The crawler is built before the first load, so one kind of rock does for both.
		return maxf(0.0,walls+0.5-on_board)
	var next:=String(info["next_rock"])
	var to_bake:=float(host.sim.get_outcrop(next).get("bulk_stock_kg",0.0)) if not next.is_empty() else 0.0
	return minf(maxf(walls-(on_board-to_bake),0.5-to_bake),walls+float(info["max_load_kg"])-on_board)

func take_rock(why: String, short: float) -> Dictionary:
	if float(recovery.cache_info().get("stored_kg",0.0))>1e-6:
		if low_for_arm_job():
			return charge_for(why)
		return build_step(why.trim_suffix("."),"%.1f kg still to take."%short,"cache_take_button")
	return gather_rock({"title":why.trim_suffix(".")},recovery.bulk_in_probe_kg()+short)

## Metal lies near the furnace: worth knowing before the climb back up.
func salvage_hint() -> String:
	if recovery==null or not recovery.off_spine() or not recovery.can_melt() or refit.wheels_first() or recovery.cast_info("road-wheels").get("cast",true):
		return ""
	var piece: Dictionary=recovery.nearest_hulk()
	return "" if piece.is_empty() else "While you are down here, the %s holds metal for faster wheels: %s. Recovery → Salvage has the steps."%[recovery.HULK_NAMES[piece["section"]],host.direction_text(recovery.hulk_offset(piece)).to_lower()]

## Said before the drive down, so nobody climbs back up for what is already there.
func pieces_below() -> String:
	return "" if recovery.nearest_hulk().is_empty() else " The pieces you cut off the wreck are already down there."

func lead_salvage() -> void:
	refit.asked=true
	chosen_id=""
	goal_closed=""
	recovery.refresh()
	refresh()

func furnace_site_step(info: Dictionary, p: Dictionary, why: String) -> Dictionary:
	if not workshop_first and not p.get("off_spine",false):
		# The furnace melts the wreck's metal and the launch carries what is left of it, so the cutting
		# is done now, while the wreck is up here: later it would take another climb.
		var shed:=cut_wreck({"title":"Shed the dead weight"},host.sim.get_flight_readiness(),"A ton of dead hull holds you down. Cut loose, it slides to the basin floor, and its metal becomes mirrors, a nozzle and a tank.")
		if not shed.is_empty():
			return shed
	if not p.get("off_spine",false) or not p.get("on_level_ground",true):
		var down:=first_steps_down(p,why+" You have the rock to build a sun furnace."+pieces_below())
		if not down.is_empty():
			return down
	var site:=String(info["site_blocker"])
	if site.is_empty():
		return furnace_visit(info,p,"This is good ground for the sun furnace.")
	var at: PackedFloat64Array=host.sim.get_position()
	var here:=Vector2(at[0],at[1])
	if here.distance_to(FURNACE_SPOT)>1.0:
		return look_step("The sun furnace needs level ground clear of the ramp.",steer_to(FURNACE_SPOT,p),FURNACE_SPOT)
	return look_step("The sun furnace does not fit here: %s."%site.to_lower(),"hold D to turn right 30°, then hold W to drive 2 m")

func first_steps_down(p: Dictionary, why: String) -> Dictionary:
	if not host.sim.get_campaign_crusher_lot().is_empty():
		return {"text":why+" Take the sample out of the fixture so the arms can fold for driving.","label":"Release sample","module":"release_fixture","enabled":true,"control":"Research → Release"}
	if p.get("off_spine",false):
		return look_step("You are on the ramp.",down_the_ramp(p)+"hold W to reach the basin floor",RAMP_FOOT)
	if float(p["reserve_j"])<0.5*float(p["capacity_j"]):
		return charge_for(why)
	return look_step(why+" Take it down to the basin floor.",down_the_ramp(p)+"hold W to drive down the ramp",RAMP_FOOT)

# The ramp is little wider than the wreck, so the turn is counted from where the
# hull points now. Seen from the parking spot its foot is 90° to the right.
func down_the_ramp(p: Dictionary) -> String:
	var at: PackedFloat64Array=host.sim.get_position()
	var turn:=SurveyNavigation.bearing(RAMP_FOOT-Vector2(at[0],at[1]),float(p.get("heading_degrees",0.0)))
	return "" if absf(turn)<4.0 else "hold %s to turn %s %.0f°, then "%["D" if turn>0.0 else "A","right" if turn>0.0 else "left",absf(turn)]

# Arm work at the furnace. The hull stops with it ahead and a little to port.
func furnace_visit(info: Dictionary, p: Dictionary, why: String) -> Dictionary:
	var order: Dictionary=recovery.furnace_order(info)
	if not recovery.furnace_in_reach(info):
		return look_step(why,steer_to(furnace_stop(info),p) if info["built"] else "hold D to turn right 30°, then hold W to drive 2 m").merged({"jose":"furnace","to":furnace_stop(info)} if info["built"] else {})
	if low_for_arm_job():
		return charge_for(why)
	if not host.sim.get_campaign_crusher_lot().is_empty():
		return {"text":why+" Take the sample out of the fixture first.","label":"Release sample","module":"release_fixture","enabled":true,"control":"Research → Release"}
	if not String(order["blocker"]).is_empty():
		var slow: bool=String(order["blocker"]).begins_with("Still ")
		return {"text":why+" "+String(order["blocker"]),"label":"View eye","module":"look","enabled":true,"control":"View eye, press T to speed up time until it is done" if slow else "View eye, wait for a moment"}
	var step:=build_step(why.trim_suffix("."),"The arm does the work from here.","furnace_button")
	step["on_floor"]=true
	return step

func furnace_stop(info: Dictionary) -> Vector2:
	return arm_stop(Vector2(info["hearth"][0],info["hearth"][1]))

# Where the wreck parks to work something on the floor with the port arm.
func arm_stop(thing: Vector2) -> Vector2:
	var ahead:=arm_ahead(thing)
	return thing-ahead*FURNACE_AHEAD_M+ahead.rotated(PI/2.0)*FURNACE_LEFT_M

# The way the hull points then, on the ground plane.
func arm_ahead(thing: Vector2) -> Vector2:
	var at: PackedFloat64Array=host.sim.get_position()
	var away:=thing-Vector2(at[0],at[1])
	# Passing it at arm's length: turn a little further right than straight at it.
	return away.rotated(asin(clampf(FURNACE_LEFT_M/maxf(away.length(),FURNACE_LEFT_M),0.0,1.0))).normalized()

func steer_to(spot: Vector2, p: Dictionary) -> String:
	var at: PackedFloat64Array=host.sim.get_position()
	var way:=spot-Vector2(at[0],at[1])
	var turn:=SurveyNavigation.bearing(way,float(p.get("heading_degrees",0.0)))
	return ("" if absf(turn)<4.0 else "hold %s to turn %s %.0f°, then "%["D" if turn>0.0 else "A","right" if turn>0.0 else "left",absf(turn)])+"hold W to drive %.0f m"%maxf(1.0,way.length())

func thruster_job(goal: Dictionary, records: Array, question: String) -> Dictionary:
	for record in records:
		var step:=research_step(record["lot"],question,goal)
		if not step.is_empty() and (step["target"]["state"]=="ready" or Plan.thruster_ready(record,question)):
			return step
	return {}

## The nozzle and valve are machined from 100 g of finished part, and refining
## throws some of the rock away, so a lighter specimen is never worth starting.
const THRUSTER_LOT_KG := 0.2
func thruster_part(goal: Dictionary, records: Array) -> Dictionary:
	var step:=thruster_job(goal,records,"form_thruster")
	if not step.is_empty():
		return step
	var heavy: Dictionary={"campaign_research":records.filter(func(r): return float(r.get("collected_mass_kg",0.0))>=THRUSTER_LOT_KG)}
	for kind in ["conductor","insulator"]:
		var target:=Plan.component_target(heavy,kind)
		if target.has("question_id"):
			step=research_step(target["lot"],target["question_id"],goal)
			if not step.is_empty():
				return step
	var heavy_one:=fetch_specimen(goal,THRUSTER_LOT_KG,Callable(),"thruster")
	if not heavy_one.is_empty() or workshop_first:
		return heavy_one
	return look_step("The nozzle needs a specimen of 0.2 kg, and none is left on the ledge. It sheds fresh pieces a day after you took the last.","press T to speed up time until new pieces lie there")

# The fire test needs a few grams of gas. Warming a small sample shows which
# rock gives gas off, and a whole sample of that rock holds enough for the test.
func gas_for_test(goal: Dictionary, why: String="") -> Dictionary:
	var bake: Dictionary=recovery.bake_target()
	if why.is_empty():
		why="The fire test needs %.0f g of gas."%(1000.0*float(host.sim.get_flight_readiness()["test_gas_kg"]))
	if bake.get("baking",false):
		return {"text":"%s. The rock is baking, and its gas goes into the tank."%goal["title"],"label":"View eye","module":"look","enabled":true,"control":"View eye, wait for the bake to finish (%.0f%% done)"%(100.0*float(bake.get("progress",0.0)))}
	if bake.get("measured",false) and bake.get("worthwhile",false):
		var refusal:=String(bake.get("blocker",""))
		if refusal.begins_with("Charge to "):
			return charge_for(why)
		if refusal.is_empty():
			return build_step(goal["title"],why+" The rock on board gives it off when baked.","bake_button")
	# One small sample may not hold enough, so every one in hand counts.
	for question in ["capture_gas","outgas_test"]:
		for record in latest_snapshot.get("campaign_research",[]):
			if not sizeable(record) and not recovery.portion_rocks().is_empty():
				continue
			var next:=Plan.gas_question(record,question)
			if not next.is_empty() and record.get("questions",[]).any(func(q): return q["id"]=="inspect" and q["state"] in ["ready","blocked"]):
				next="inspect"
			var step:=research_step(record["lot"],next,goal) if not next.is_empty() else {}
			if not step.is_empty():
				return step
	# More of a rock that is known to hold gas, else one nobody has warmed yet.
	var untried: Array=[]
	var gassy: Array=[]
	for rock in recovery.portion_rocks():
		var known: Dictionary=host.sim.get_bulk_degas(rock)
		if not known.get("measured",false):
			untried.append(rock)
		elif known.get("worthwhile",false):
			gassy.append(rock)
	if not gassy.is_empty():
		return take_portion(goal["title"],gassy,why+" Take another portion of rock that gives gas off.")
	if not untried.is_empty():
		return take_portion(goal["title"],untried,why+" Take a portion of rock, then warm it to see if it gives gas off.")
	if not workshop_first and recovery.sources().all(func(s): return not String(s["id"]).begins_with(CrashSite.OUTCROP["id"]+":") or host.sim.get_body_center(s["id"]).size()!=3):
		var cut:=build_step(goal["title"],why+" There is frost in the cracks of the outcrop. Cut a sample off it, then warm that.","outcrop_button")
		if not recovery.outcrop_info().is_empty() and (not recovery.outcrop_button.disabled or host.survival_energy().get("off_spine",false)):
			return cut
	return fetch_specimen(goal,0.0,Callable(),"gas")

# Every dead section cut off is weight the thruster no longer has to lift.
func cut_wreck(goal: Dictionary, f: Dictionary, why: String="") -> Dictionary:
	var core: Dictionary=host.sim.get_flight_core()
	if why.is_empty():
		why="The thruster pushes with %.0f N and the wreck weighs %.0f N."%[float(f["thrust_n"]),float(f["weight_n"])]
	if not String(core.get("cutting","")).is_empty():
		return {"text":"%s. %s The arm is cutting dead weight off."%[goal["title"],why],"label":"View eye","module":"look","enabled":true,"control":"View eye, wait for the cut to finish (%.0f%% done)"%(100.0*float(core.get("progress",0.0)))}
	for section in core.get("sections",[]):
		if section["stripped"]:
			continue
		var refusal:=String(section["blocker"])
		if refusal.begins_with("Charge to "):
			return charge_for(why)
		if refusal=="Deploy the port arm with its tool fitted":
			var arm: Dictionary=host.sim.get_arm_state(0)
			if arm.get("deploying",false) or arm.get("stowing",false):
				return {"text":"%s. %s The arm that cuts it is unfolding."%[goal["title"],why],"label":"View eye","module":"look","enabled":true,"control":"View eye, wait for the arm"}
			return {"text":"%s. %s The arm can cut dead weight off once it is unfolded with its tool fitted."%[goal["title"],why],"label":"Show me","module":"arm_step","enabled":true,"control":"Research → "+("Unfold arm" if arm_folded() else "Fit tool")}
		return build_step(goal["title"],why+" Cut dead weight off.","strip_buttons:"+String(section["id"]))
	return {}

# Time cannot be sped up with a sample in the fixture, so that comes out first.
func clear_to_wait(g: Dictionary) -> Dictionary:
	if not "press T" in String(g.get("control","")) or host.sim.get_campaign_crusher_lot().is_empty():
		return g
	return {"text":String(g["text"])+" Take the sample out of the fixture before you speed up time.","label":"Release sample","module":"release_fixture","enabled":true,"control":"Research → Release"}

# What the fabricator can add now, or the rock it needs for that.
func upgrade_step(job: Dictionary, chosen:=false) -> Dictionary:
	var recipe:=String(job["id"]).trim_prefix("upgrade:")
	var rock: String=recovery.fab_rock(recipe)
	var needed:=float(recovery.fab_info().get("recipes",{}).get(recipe,{}).get("rock_kg",0.0))
	# The rock comes first: the mining bot that fetches it may have to be
	# parked for the upgrade itself.
	if rock.is_empty():
		return {}
	if rock_in_cache(rock)+1e-6<needed:
		# Rock from the basin is worth a drive only for a part the player asked for.
		if chosen and not recovery.miner_reaches(rock):
			return basin_trip(job,rock,needed)
		return fetch_rock(job,rock,needed)
	var blocker: String=job["blocker"]
	if (blocker.is_empty() and low_for_arm_job()) or (chosen and blocker.ends_with("recharge first.")):
		return charge_for("%s. %s"%[job["title"],job["gain"]])
	if chosen and blocker=="Finish or release the fixture first.":
		return {"text":String(job["title"])+". The arm is busy holding a sample in the fixture. Take it out first.","label":"Release sample","module":"release_fixture","enabled":true,"control":"Research → Release"}
	if blocker.is_empty() or blocker==recovery.OFF_SPINE or blocker.begins_with("The probe is turned"):
		return build_step(job["title"],job["gain"],job["control"])
	if blocker.begins_with("Return to the crash site"):
		return go_to_crash_site("%s. %s"%[job["title"],job["gain"]])
	if blocker.begins_with("Fit a drill bit to the probe, or park"):
		return park_miner(job["title"],"The bot has to stand still at its dock for this.")
	return {}

func next_upgrade() -> Dictionary:
	if fix_it==null or recovery==null:
		return {}
	# The fabricator stays on the ground, so an upgrade skipped before the launch
	# must not call the probe back.
	if recovery.departure_info().get("in_orbit",false):
		return {}
	for job in fix_it.upgrades():
		# Lab parts answer a question the player chooses to ask, in Engineering.
		if PART_RECIPES.values().has(String(job["id"]).trim_prefix("upgrade:")):
			continue
		var step:=upgrade_step(job)
		if not step.is_empty():
			return step
	var bot: Dictionary=recovery.bot_info()
	var cache: Dictionary=recovery.cache_info()
	if not bot.is_empty() and not bot.get("working",false) and float(cache.get("stored_kg",0.0))+float(bot.get("cargo_capacity_kg",1.0))<=float(cache.get("capacity_kg",0.0)):
		if rock_left(String(bot.get("outcrop_id",""))):
			return build_step("The mining bot is parked","It can bring in rock while you do something else.","bot_work_button")
		return next_outcrop(bot)
	return {}

# The bot includes its own bit; even an old save without probe tooling can build it.
func second_miner() -> Dictionary:
	if recovery==null or recovery.bot_info().is_empty() or recovery.departure_info().get("in_orbit",false):
		return {}
	var second: Dictionary=recovery.bot2_info()
	if not second.is_empty():
		var cache: Dictionary=recovery.cache_info()
		var room: bool=float(cache.get("stored_kg",0.0))+float(second.get("cargo_capacity_kg",1.0))<=float(cache.get("capacity_kg",0.0))
		if second.get("working",false) or not room or not rock_left(String(second.get("outcrop_id",""))):
			return {}
		return build_step("The second mining bot is parked","It can bring in rock while you do something else.","bot2_work_button")
	if host.sim.get_outcrop(CrashSite.SCOUT["next_site"]["id"]).is_empty():
		return {}
	var title:="Second mining bot"
	var refusal: String=recovery.station_request_blocker("bot2")
	if refusal.begins_with("Return to the crash site"):
		return go_to_crash_site(title+".")
	if refusal=="Finish or release the fixture first.":
		return {"text":title+". The arm is busy holding a sample in the fixture. Take it out first.","label":"Release sample","module":"release_fixture","enabled":true,"control":"Research → Release"}
	if low_for_arm_job() or refusal.contains("J stored"):
		return charge_for(title+".")
	if refusal.contains("4.0 kg"):
		return gather_rock({"title":title},4.0)
	if refusal.is_empty() or refusal==recovery.OFF_SPINE or refusal.begins_with("The probe is turned"):
		return build_step(title,"Its own drill is part of its fabrication. Your probe keeps its tools.","bot2_build_button")
	return {}

func rock_left(rock: String) -> bool:
	return float(host.sim.get_outcrop(rock).get("remaining_kg",0.0))+1e-9>=0.5

# The bot has dug its outcrop out. The button steps through the outcrops it can
# reach, which is only worth doing while one of them has rock left.
func next_outcrop(bot: Dictionary) -> Dictionary:
	var worked:=String(bot.get("outcrop_id",""))
	var sites: Array=[CrashSite.OUTCROP["id"],CrashSite.SCOUT["site"]["id"],CrashSite.SCOUT["next_site"]["id"]]
	if recovery.bot_target_button.disabled or not sites.any(func(rock): return rock!=worked and rock_left(rock)):
		return {}
	return build_step("The mining bot has used up its outcrop for today","Send it to one with rock left, or let it wait for daybreak.","bot_target_button")

# Only one outcrop's rock will do, so the mining bot is sent to that outcrop.
func fetch_rock(job: Dictionary, rock: String, needed: float) -> Dictionary:
	var bot: Dictionary=recovery.bot_info()
	# The mining bot stays on the ledge: rock from out in the basin only comes home with the probe.
	if rock.is_empty() or bot.is_empty() or not recovery.miner_reaches(rock):
		return {}
	var named: String=recovery.rock_label(rock)
	var why: String="It needs %.1f kg of %s in the cache."%[needed,named]
	if String(bot.get("outcrop_id",""))==rock:
		if not bot.get("working",false):
			return build_step(job["title"],why+" The mining bot can fetch it.","bot_work_button") if rock_left(rock) else {}
		return {"text":"%s. %s %.1f kg is there, and the mining bot is fetching more."%[job["title"],why,rock_in_cache(rock)],"rock_kg":needed,"rock":rock,"label":"View eye","module":"look","enabled":true,"control":"View eye, press T to speed up time while the bot works"}
	if recovery.bot_target_button.disabled:
		return park_miner(job["title"],why+" The bot changes outcrop at its dock.")
	return build_step(job["title"],why+" Point the mining bot at that outcrop.","bot_target_button")

# A bot stopped with rock on board parks full, and then it can neither change
# outcrop nor be worked on. So it unloads before it is stopped.
func park_miner(title: String, why: String) -> Dictionary:
	var bot: Dictionary=recovery.bot_info()
	var loaded: bool=float(bot.get("cargo_kg",0.0))>1e-9
	if bot.get("working",false):
		if loaded:
			return {"text":"%s. %s It is carrying rock, so let it unload first."%[title,why],"bot_unloading":true,"label":"View eye","module":"look","enabled":true,"control":"View eye, press T to speed up time until the bot has unloaded"}
		return build_step(title,why,"bot_work_button")
	if loaded:
		return build_step(title,why+" It still holds rock, so start it again to let it unload.","bot_work_button")
	return {"text":"%s. %s It is on its way back."%[title,why],"bot_returning":true,"label":"View eye","module":"look","enabled":true,"control":"View eye, press T to speed up time until the bot is back"}

func rock_in_cache(rock: String) -> float:
	return float(recovery.station_info().get("rock_cache_kg",{}).get(rock,0.0))

func low_for_arm_job() -> bool:
	var p: Dictionary=host.survival_energy()
	return float(p["reserve_j"])<ARM_JOB_RESERVE*float(p["capacity_j"])

# Driving takes about 0.6 kJ a metre. Set out only when enough is left at the
# far end to stay clear of the critical reserve.
const DRIVE_J_PER_M := 750.0
func low_for_drive(metres: float) -> bool:
	var p: Dictionary=host.survival_energy()
	return float(p["reserve_j"])<minf(float(p["critical_reserve_j"])+8000.0+DRIVE_J_PER_M*metres,0.75*float(p["capacity_j"]))

## One press sleeps until the battery is there and turns the same circuits back on.
## Hibernate, Recharge, CPU ON and Restore eye used to be four presses, some twenty
## times on the way to orbit.
func charge_control() -> String:
	return "Power → "+power_screen.charge_words()

func charge_for(why: String) -> Dictionary:
	return {"text":why+" Charge the battery first.","label":"Power","module":"Power","enabled":true,"control":charge_control()}

func go_to_crash_site(why: String) -> Dictionary:
	return {"text":why,"label":"Recovery","module":"Recovery","enabled":true,"place":0,"control":"Recovery → José, take the wheel"}

## Share of a full battery an arm job should start with: enough for the job,
## the circuits it needs and a margin above the critical reserve.
const ARM_JOB_RESERVE := 0.25

## A Recovery button by its name, or by "group:key" for one of a set.
func recovery_control(control: String) -> Variant:
	if control.contains(":"):
		return recovery.get(control.get_slice(":",0)).get(control.get_slice(":",1))
	return recovery.get(control)

func build_step(title: String, why: String, control: String) -> Dictionary:
	return {"text":"%s. %s"%[title,why],"label":"Show me","module":"fix_it_step","enabled":true,"control":"Recovery → "+String(recovery_control(control).text),"advice":{"id":control,"module":"Recovery","control":control}}

# Rock for a building is drilled into the probe, then stored in the cache.
func gather_rock(job: Dictionary, needed: float) -> Dictionary:
	var stored: float=float(recovery.cache_info().get("stored_kg",0.0))
	var short: float=needed-stored-recovery.bulk_in_probe_kg()
	var why: String="It needs %.1f kg of rock in the cache."%needed
	if recovery.cache_info().is_empty():
		why="It needs %.1f kg of rock on board."%needed
	if short<=1e-6 and recovery.cache_request_blocker("store").is_empty():
		return build_step(job["title"],why,"cache_store_button")
	# Once there is a mining bot it can fetch rock while the probe is free.
	var bot: Dictionary=recovery.bot_info()
	if not bot.is_empty():
		if not bot.get("working",false):
			return build_step(job["title"],why+" The mining bot can fetch it.","bot_work_button") if rock_left(String(bot.get("outcrop_id",""))) else next_outcrop(bot)
		return {"text":"%s. %s %.1f kg is there, and the mining bot is fetching more."%[job["title"],why,stored],"rock_kg":needed,"label":"View eye","module":"look","enabled":true,"control":"View eye, press T to speed up time while the bot works"}
	if host.sim.get_fitted_drill_bit().is_empty():
		return expedition.drill_step(job)
	var refusal: String=recovery.drill_request_blocker()
	return build_step(job["title"],why+" %.1f kg still to drill."%maxf(short,0.0),"drill_button") if refusal.is_empty() else {}

# Crash-site work needs the probe back where it woke. The way up is one ramp:
# line up with its foot, climb it, and José parks the probe.
## Where NEXT wants the probe to stand, for the mark in the picture.
var drive_goal := Vector2.INF
const RAMP_FOOT := Vector2(0.0,14.0)
func way_home(g: Dictionary, p: Dictionary) -> Dictionary:
	if not host.sim.get_campaign_crusher_lot().is_empty():
		var clear: Dictionary={"text":"The arm is busy holding a sample in the fixture. Take it out first.","label":"Release sample","module":"release_fixture","enabled":true,"control":"Research → Release"}
		if g.has("suggested_project"):
			clear["suggested_project"]=g["suggested_project"]
		return clear
	if float(p.get("drive_force_n",0.0))<=0.0:
		return g
	var at: PackedFloat64Array=host.sim.get_position()
	var here:=Vector2(at[0],at[1])
	var advice: Dictionary={"label":"View eye","module":"look","enabled":true,"text":"The next job is back at the crash site, up on the rock. Drive there, or press J and José does."}
	if g.has("suggested_project"):
		advice["suggested_project"]=g["suggested_project"]
	if p.get("off_spine",false):
		if expedition.beyond(here):
			var over:=expedition.cross_rift(p,advice["text"])
			if g.has("suggested_project"):
				over["suggested_project"]=g["suggested_project"]
			return over
		if low_for_drive(here.length()):
			return charge_for(advice["text"]+" The way there would run the battery low.").merged({"suggested_project":g.get("suggested_project",{})} if g.has("suggested_project") else {})
		var to_foot:=(expedition.way_round(RAMP_FOOT) if here.y>RAMP_FOOT.y+1.0 or absf(here.x)>=0.9 else RAMP_FOOT)-here
		var climbing: bool=here.y<=RAMP_FOOT.y+1.0 and absf(here.x)<0.9
		# The top of the ramp is narrow, so the climb aims at the parking spot.
		var turn:=SurveyNavigation.bearing(-here if climbing else to_foot,float(p.get("heading_degrees",0.0)))
		var steer:="" if absf(turn)<(1.5 if climbing else 4.0) else "hold %s to turn %s %.0f°, then "%["D" if turn>0.0 else "A","right" if turn>0.0 else "left",absf(turn)]
		advice["control"]="View eye, "+steer+("hold W to climb the ramp to the wreck" if climbing else "hold W to drive %.0f m"%to_foot.length()+(" to the foot of the ramp" if to_foot.is_equal_approx(RAMP_FOOT-here) else " round what stands in the way"))
		advice["to"]=Vector2.ZERO if climbing else here+to_foot
		advice["jose"]="home"
		return advice
	if (absf(at[1])>0.005 or absf(float(p.get("heading_degrees",0.0)))>0.05) and not recovery.jose_button.disabled:
		advice["module"]="Recovery"
		advice["place"]=0
		advice["label"]="Recovery"
		advice["control"]="Recovery → José, take the wheel"
		return advice
	# Too far aft on the rock, José sees only the rubble ridge.
	if at[0]<recovery.RIDGE_SPLIT_X and absf(at[1])>0.005:
		advice["control"]="View eye, "+steer_to(Vector2.ZERO,p)
		advice["to"]=Vector2.ZERO
		return advice
	return g

func arm_working() -> bool:
	return recovery!=null and recovery.state not in ["idle","complete","blocked"]

# Work the reserve cannot carry is lost half done, so charging comes first.
# Seated lots block the recharge, so the fixture is released before that.
func charge_first(g: Dictionary, p: Dictionary) -> Dictionary:
	var target: Dictionary=g.get("target",{})
	if target.is_empty() or not PurposeGuide.needs_charge(target,p):
		return g
	# The big button in Research sleeps by itself before heating.
	if press!=null and not workshop_first:
		return g
	var why: String="The battery is too low for the next experiment (%s). Charge it first, or the work is lost half done."%String(target["question"])
	var advice: Dictionary={"text":why,"label":"Power","module":"Power","enabled":true,"control":charge_control()}
	if not host.sim.get_campaign_crusher_lot().is_empty():
		advice={"text":why,"label":"Release sample","module":"release_fixture","enabled":true,"control":"Research → Release"}
	if g.has("suggested_project"):
		advice["suggested_project"]=g["suggested_project"]
	return advice

# Planner targets include several record shapes. Resolve the exact current
# native question before displaying a button or naming it in the guide.
func live_project_target(item: Dictionary) -> Dictionary:
	var target:=Planner.project_target(item).duplicate()
	if not research_available() or not target.has("lot") or not target.has("question_id") or not host.sim.get_research_samples().has(target["lot"]):
		return {}
	var questions: Array=host.sim.get_research_questions(target["lot"])
	for q in questions:
		if q["id"]==target["question_id"] and q["state"] in ["ready","blocked"]:
			# The fixture only takes a specimen that has been looked at.
			var unseen: bool=questions.any(func(o): return o["id"]=="inspect" and o["state"] in ["ready","blocked"])
			if unseen and q["id"]!="inspect" and q["state"]=="blocked" and (String(q["explanation"]).to_lower().begins_with("seat ") or String(q["explanation"]).contains("secured sample") or String(q["explanation"]).begins_with("optical characterization")):
				return live_project_target({"lot":target["lot"],"question_id":"inspect","why":item["why"]})
			target["question"]=q["question"]
			target["state"]=q["state"]
			target["reason"]=q["explanation"]
			if q.has("work_j"):
				target["work_j"]=q["work_j"]
			target["purpose"]=String(target.get("purpose",Planner.PURPOSES.get(q["id"],item["why"])))
			return target
	return {}

# Select a destination only, never execute a recipe. Refresh from live native
# observations before following a target; the selected research gate stays visible.
func active_goal_guidance() -> Dictionary:
	if chosen_id.is_empty():
		return {}
	for item in entries:
		if item["id"]!=chosen_id:
			continue
		var title: String=item["title"]
		var route: Dictionary=item.get("prototype",{})
		if item["state"]=="PROTOTYPE INSTALLED" and chosen_id in PLAN_LED:
			# An installed instrument still has its first measurement to make.
			var use:=plan_step(item)
			if not use.is_empty():
				return use
		if item["state"]=="PROTOTYPE INSTALLED" and route.is_empty():
			# D11: name what the installed milestone actually unlocks, reusing
			# the project's own already-written explanation instead of a
			# generic "review the capability" line.
			return {"text":"GOAL: "+title+" — "+String(item["why"]),"label":"Hardware","module":"Hardware","enabled":true}
		# These two go on after their first part: the lens, then the thruster.
		var onward:=next_sight() if chosen_id=="optics" and host.eye_online else next_flight() if chosen_id=="propulsion" and route.get("state")=="complete" else {}
		if chosen_id=="propulsion" and route.get("state")=="complete" and refit.wheels_first():
			onward=refit.wheels()
		elif chosen_id=="propulsion" and route.get("state")=="complete" and not workshop_first:
			onward=launch_road()
		if onward.is_empty() and chosen_id=="propulsion" and route.get("state")=="complete":
			onward=next_hop()
		if not onward.is_empty():
			return clear_to_wait(onward)
		if not route.is_empty():
			if route["state"]=="acquire" or (chosen_id=="solar" and int(latest_snapshot["survival_energy"].get("collector_mounts_used",0))<int(latest_snapshot["survival_energy"].get("collector_mounts",0)) and route["state"]=="complete"):
				var rock:=part_rock({"id":chosen_id,"title":title,"why":String(item["why"])},"conductor")
				if not rock.is_empty():
					return rock
			if route["state"]=="complete":
				return {"text":"GOAL: "+title+" — "+route["reason"],"label":"Power","module":"Power","enabled":true,"control":"Power → review installed capability"}
			if route["state"]=="acquire":
				return acquire_guidance(title,route)
		if chosen_id in FABRICATED:
			var part:=lab_part_step(item)
			if not part.is_empty():
				return part
		if chosen_id in PLAN_LED:
			var step:=plan_step(item)
			if not step.is_empty():
				return step
		var target:=live_project_target(item)
		if target.has("lot") and target.has("question_id"):
			var label: String=target.get("question",target["question_id"])
			var context: String=target.get("purpose","Review the experiment and its native requirements.")
			var array_note: String=String(item.get("prototype",{}).get("array",""))
			if not array_note.is_empty():
				context=array_note+" "+context
			return {"text":"GOAL: %s | NEXT: %s (%s) — %s%s"%[title,label,target["lot"],context," [SETUP REQUIRED]" if target.get("state")=="blocked" else " [READY]" if target.get("state")=="ready" else ""],"label":"Go to experiment","module":"goal_research","enabled":true,"target":target}
		if chosen_id=="endurance":
			return {"text":"Review generation and switch off unused loads.","label":"Power","module":"Power","enabled":true,"control":"Power → review reserve and switch off unused circuits"}
		return alternative_goal_guidance(title, "No runnable experiment for this project yet.")
	return {}

## A goal that is reached, or that the probe no longer needs, makes way for the
## next useful step. The card says so until its button is pressed.
var chosen_title := ""
var goal_closed := ""
func close_finished_goal() -> void:
	if chosen_id.is_empty() or entries.is_empty() or not host.eye_online:
		return
	var why:="is no longer needed"
	if chosen_id=="endurance":
		var power: Dictionary=host.survival_energy()
		why="is done. The battery is back up to %.0f%%"%(100.0*float(power["reserve_j"])/maxf(float(power["capacity_j"]),1.0))
	for item in entries:
		if item["id"]==chosen_id:
			chosen_title=item["title"]
			var built: bool=item["state"] in ["PROTOTYPE INSTALLED","PROTOTYPE REFERENCE CHECKED"] and Plan.for_item(item,latest_snapshot)["next"].is_empty()
			if not built and not (chosen_id=="arm" and item["state"]=="OPERATING"):
				return
			why="is done"
			# A record of which lot was used is for the project's own page.
			if not "receipt" in String(item["why"]):
				why+=". "+String(item["why"]).trim_suffix(".")
	goal_closed="Your goal %s%s. This is a good next step, or pick another project in Engineering."%["" if chosen_title.is_empty() else "\"%s\" "%chosen_title,why]
	chosen_id=""
	chosen_title=""

## Optional research is left with one press; what is done of it stays done.
func back_to_main_path() -> void:
	chosen_id=""
	goal_closed=""
	refresh()

## Lab parts the fabricator makes, and the project each belongs to.
const PART_RECIPES := {"instrument:higher_load":"strong-press","instrument:burn":"reaction-cell"}
## Projects that end in something the fabricator makes.
const FABRICATED := ["instrument:higher_load","instrument:burn","arm"]

func lab_parts() -> Dictionary:
	return host.sim.get_fabricator(CrashSite.FAB["id"]) if host.sim.has_method("get_fabricator") else {}

func stood_top(lot: String) -> bool:
	return latest_snapshot.get("campaign_research",[]).any(func(r): return r["lot"]==lot and Planner.positive_value(r.get("no_fracture_at_n")) and float(r["no_fracture_at_n"])>=750.0)

# A lab part follows its plan: the fabricator and a proven rock first, by the
# same steps as every other building, then the part, then the test it is for.
func lab_part_step(item: Dictionary) -> Dictionary:
	var next: Dictionary=Plan.for_item(item,latest_snapshot)["next"]
	var goal: Dictionary={"id":item["id"],"title":String(item["title"]),"why":String(next.get("title",""))+"."}
	var out: Dictionary={}
	if next.has("question_id"):
		out=research_step(next["lot"],next["question_id"],goal)
	elif next.has("gas") and recovery!=null:
		out=gas_for_test(goal,"The reaction test needs 2 g of gas.")
	elif next.has("recipe") and fix_it!=null and recovery!=null:
		for job in fix_it.upgrades():
			if job["id"]=="upgrade:"+String(next["recipe"]):
				out=upgrade_step(job,true)
		if out.is_empty():
			# The rock is proven but not in the cache, and nothing fetches it yet.
			out=next_build()
	elif next.get("module","")=="Recovery" and next.has("building"):
		if next.has("prove") and fix_it!=null and recovery!=null:
			for job in fix_it.builds():
				if job["id"]=="prove-hard":
					out=prove_hard(job)
		if out.is_empty():
			out=hard_rock_guidance()
		if out.is_empty():
			out=next_build()
	elif item["id"]=="arm" and next.get("module","")=="Recovery":
		out=fetch_specimen(goal,0.0)
	if out.is_empty() and item["id"]=="arm" and not next.is_empty():
		out={"text":"GOAL: %s — %s. %s"%[item["title"],next["title"],next.get("note","")],"label":"Recovery","module":"Recovery","enabled":true,"control":"Recovery → Fabricator"}
	out.erase("suggested_project")
	return way_home(out,host.survival_energy()) if out.get("module","") in ["fix_it_step","goal_recovery"] else out

## Projects whose card follows the plan that Engineering shows. The evidence tree
## behind the battery once sent the card to a crushed specimen for ever (report 17).
const PLAN_LED := ["battery","acoustics","instrument:metrology","instrument:xrf","instrument:fragments"]

func plan_step(item: Dictionary) -> Dictionary:
	var next: Dictionary=Plan.for_item(item,latest_snapshot)["next"]
	if next.is_empty():
		return {}
	var goal: Dictionary={"id":item["id"],"title":String(item["title"]),"why":String(next["title"])+"."}
	if next.has("cell_action"):
		return cell_guidance(item,next)
	if next.has("question_id"):
		var research:=research_step(next["lot"],next["question_id"],goal)
		if not research.is_empty():
			research.erase("suggested_project")
			return research
	if next.has("part"):
		return part_rock(goal,String(next["part"]))
	if next.get("module","")!="Recovery":
		return {}
	var fetch:=fetch_specimen(goal,0.02)
	if fetch.is_empty() and recovery!=null and not recovery.portion_rocks().is_empty():
		fetch=take_portion(item["title"],recovery.portion_rocks(),String(next["title"])+". Take a portion of rock from the cache.")
	if fetch.is_empty() and recovery!=null:
		fetch={"text":"GOAL: %s — %s. Every loose specimen here is collected, so cut a fresh one from the outcrop: each cut gives one whole 100 g specimen."%[item["title"],next["title"]],"label":"Recovery","module":"Recovery","enabled":true,"control":"Recovery → Cut outcrop sample"}
	return at_crash_site(fetch)

# The cell lab, or whatever stands in its way: a seated sample, a dark circuit,
# a folded arm or a flat battery.
func cell_guidance(item: Dictionary, next: Dictionary) -> Dictionary:
	var action:=String(next["cell_action"])
	var why:="GOAL: %s — %s."%[item["title"],next["title"]]
	if not host.sim.get_campaign_crusher_lot().is_empty():
		return {"text":why+" Take the sample out of the fixture first.","label":"Release sample","module":"release_fixture","enabled":true,"control":"Research → Release"}
	var watts: PackedFloat64Array=host.sim.get_power_allocations()
	if watts[0]<50.0:
		return power_step(why+" The lab needs the optics.","sensor_button")
	if watts[3]<=0.0:
		return power_step(why+" The lab needs its thermal circuit.","thermal_button")
	if action in ["manufacture","install_battery"] and not bool(host.sim.get_arm_state(0).get("tool_attached",false)):
		return {"text":why+" The arm does this job, with its tool fitted.","label":"Research","module":"arm_step","enabled":true,"control":"Research → "+research_tool_button.text}
	if float(latest_snapshot["survival_energy"].get("reserve_j",0.0))<float(latest_snapshot["survival_energy"].get("critical_reserve_j",0.0))+CELL_WORK_J:
		return charge_for(why)
	return {"text":why+" "+String(next["note"]),"label":"Go to cell lab","module":"cell_step","enabled":true,"step":next,"control":"Research → Experimental Cell Lab → "+CellLabPanel.button_name(action)}

## More than any one cell lab step takes.
const CELL_WORK_J := 400.0

# ------------------------------------------------------- rock for a made part
## Enough of one rock for two large samples.
const PART_LOAD_KG := 0.6

func at_crash_site(step: Dictionary) -> Dictionary:
	step.erase("suggested_project")
	if step.get("module","") in ["goal_recovery","Recovery","fix_it_step"] and not step.get("on_floor",false) and not step.has("place"):
		return way_home(step,host.survival_energy())
	return clear_to_wait(step)

func makes_part(rock: String, kind: String) -> bool:
	return Planner.rock_makes(latest_snapshot.get("campaign_research",[]),rock,kind)

func cannot_make_part(rock: String, kind: String) -> bool:
	return Planner.rock_never_makes(latest_snapshot.get("campaign_research",[]),rock,kind)

# A specimen big enough to become a part: one lying about, else a large sample
# of cache rock, else the next step toward having such rock in the cache.
func part_rock(goal: Dictionary, kind: String) -> Dictionary:
	if recovery==null:
		return {}
	var proven:=fetch_specimen(goal,Planner.PART_LOT_KG,func(rock): return makes_part(rock,kind))
	if not proven.is_empty():
		return at_crash_site(proven)
	var untried:=fetch_specimen(goal,Planner.PART_LOT_KG,func(rock): return not cannot_make_part(rock,kind))
	if not untried.is_empty() and recovery.portion_rocks(true).filter(func(rock): return makes_part(rock,kind)).is_empty():
		return at_crash_site(untried)
	var why:="%s. It needs a %s"%[goal["title"],kind]
	if recovery.station_info().is_empty():
		var hard:=hard_rock_guidance()
		var build:=hard if not hard.is_empty() else next_build()
		if not build.is_empty() and build.has("text") and not String(build["text"]).is_empty():
			build["text"]="%s, and no loose specimen is big enough to make one. The research station cuts large samples of rock. %s"%[why,build["text"]]
		return at_crash_site(build)
	var p: Dictionary=host.survival_energy()
	var stocked: Array=recovery.portion_rocks(true).filter(func(rock): return not cannot_make_part(rock,kind))
	var known: Array=stocked.filter(func(rock): return makes_part(rock,kind))
	if not known.is_empty():
		return at_crash_site(take_portion(goal["title"],known,"This rock has made a good %s before. Take a large sample of it."%kind,true))
	var basin: Dictionary=basin_rock(kind,true)
	var bot_rock:=mined_rock(kind,true)
	if basin.is_empty() and bot_rock.is_empty():
		if not stocked.is_empty():
			return at_crash_site(take_portion(goal["title"],stocked,"It needs a %s. Take a large sample of rock that has not been tried, then melt, refine and test it."%kind,true))
		bot_rock=mined_rock(kind,false)
		basin=basin_rock(kind,false)
	# Rock on board goes into the cache before anything else is fetched.
	if not basin.is_empty() and expedition.on_board_kg(basin["id"])+rock_in_cache(basin["id"])+1e-6>=PART_LOAD_KG and expedition.on_board_kg(basin["id"])>=0.1:
		return at_crash_site(expedition.store_step([basin["id"]]))
	if not bot_rock.is_empty():
		var fetched:=fetch_rock({"title":"%s, made from %s"%[why,recovery.rock_label(bot_rock)]},bot_rock,PART_LOAD_KG)
		if not fetched.is_empty():
			return at_crash_site(fetched)
	if basin.is_empty():
		return {}
	var drill:=expedition.drill_step(goal)
	if not drill.is_empty() or host.sim.get_fitted_drill_bit().is_empty():
		return at_crash_site(drill)
	return clear_to_wait(expedition.trip_to(basin,p,"%s. %s %s."%[why,CrashSite.rock_name(basin["id"]).capitalize(),"has made one before" if makes_part(basin["id"],kind) else "has not been tried yet"],PART_LOAD_KG))

## Rock the mining bot can fetch: proven for this part, or not yet tried.
func mined_rock(kind: String, proven: bool) -> String:
	if recovery.bot_info().is_empty():
		return ""
	for rock in [CrashSite.OUTCROP["id"],CrashSite.SCOUT["site"]["id"],CrashSite.SCOUT["next_site"]["id"]]:
		if rock_left(rock) and (makes_part(rock,kind) if proven else not cannot_make_part(rock,kind)):
			return rock
	return ""

## Rock down in the basin that the probe drives to: outcrop E first, then the
## crags a survey has found on this side of the rift.
func basin_rock(kind: String, proven: bool) -> Dictionary:
	if float(host.survival_energy().get("drive_force_n",0.0))<=0.0:
		return {}
	var spots: Array=[]
	if not host.sim.get_outcrop(CrashSite.FLOOR["id"]).is_empty():
		spots.append({"id":CrashSite.FLOOR["id"],"position":CrashSite.FLOOR["native"]})
	for crag in expedition.crags():
		if expedition.beyond(expedition.spot(crag))==expedition.beyond(expedition.here()):
			spots.append(crag)
	for spot in spots:
		var rock:=String(spot["id"])
		if (rock_left(rock) or expedition.on_board_kg(rock)>=0.1) and (makes_part(rock,kind) if proven else not cannot_make_part(rock,kind)):
			return spot
	return {}

## The probe brings basin rock home for the fabricator: store what is on board, else drive out and drill.
func basin_trip(job: Dictionary, rock: String, needed: float) -> Dictionary:
	if float(host.survival_energy().get("drive_force_n",0.0))<=0.0:
		return {}
	if expedition.on_board_kg(rock)+rock_in_cache(rock)+1e-6>=needed and expedition.on_board_kg(rock)>=0.1:
		return expedition.store_step([rock])
	var spots: Array=expedition.crags().filter(func(crag): return crag["id"]==rock)
	if rock==CrashSite.FLOOR["id"]:
		spots=[{"id":rock,"position":CrashSite.FLOOR["native"]}]
	if spots.is_empty() or not rock_left(rock):
		return {}
	var drill:=expedition.drill_step({"title":job["title"]})
	if not drill.is_empty() or host.sim.get_fitted_drill_bit().is_empty():
		return drill
	return clear_to_wait(expedition.trip_to(spots[0],host.survival_energy(),"%s. It needs %.1f kg of %s."%[job["title"],needed,recovery.rock_label(rock)],maxf(0.5,needed-rock_in_cache(rock))))

func acquire_guidance(title: String, route: Dictionary, source: Dictionary = next_goal_source()) -> Dictionary:
	var excluded: Array=route.get("excluded",[])
	if source.get("unavailable",false):
		return {"text":"GOAL: "+title+" - Source availability unknown: optical recovery is unavailable. Review power and restore the optical feed before surveying.","label":"Power","module":"Power","enabled":true,"control":"Power - review reserve and optical power"}
	var note: String=" See Engineering for rejected candidates." if not excluded.is_empty() else ""
	if source.has("index"):
		if source.get("local",false):
			return {"text":"GOAL: "+title+" — Recover "+String(source["name"])+" with the arm."+note,"label":"Find specimen","module":"goal_recovery","enabled":true,"index":source["index"],"control":"Recovery → "+String(source["name"])+" → Acquire local specimen"}
		if host.survival_energy().get("drive_force_n",0.0)<=0.0:
			return {"text":"GOAL: "+title+" — Remaining source is outside this station. Ground mobility is needed first.","label":"Engineering","module":"Engineering","enabled":true,"control":"Engineering → Propulsion and ground mobility → review requirements"}
		var direction: String="+X (forward)" if source["station"]>source["position"] else "-X (back)"
		var recovered_note: String=(" %d specimen(s) already recovered and unavailable."%source["recovered_count"]) if source.get("recovered_count",0)>0 else ""
		return {"text":"GOAL: "+title+" — Uncollected source at the survey station, X=%.3f m. Current X=%.3f m; travel %s.%s In Recovery, let José take the wheel to the survey station, or stow arms and use bounded ground trials in Power."%[source["station"],source["position"],direction,recovered_note]+note,"label":"Recovery","module":"Recovery","enabled":true,"place":1 if source["station"]>0.1 else 0,"control":"Recovery → José, take the wheel"}
	return alternative_goal_guidance(title, "No uncollected sources detected (local or outside this station).")

func alternative_goal_guidance(title: String, reason: String) -> Dictionary:
	for alternative in entries:
		if alternative["id"]==chosen_id:
			continue
		var target:=live_project_target(alternative)
		if PurposeGuide.eligible_alternative(alternative,chosen_id,target):
			return PurposeGuide.alternative_advice(title,reason,alternative,target)
	return {"text":reason+" No other ready project experiment found.","label":"Engineering","module":"Engineering","enabled":true,"control":"Engineering → "+title+" → prerequisites"}

func next_goal_source(first_index: int = 0, wanted: Callable=Callable()) -> Dictionary:
	if recovery==null or not recovery.optical_online():
		return {"unavailable":true}
	var remote: Dictionary={}
	var recovered: int=0
	var pos: PackedFloat64Array=host.sim.get_position()
	var available_sources: Array=recovery.sources()
	for i in range(first_index,available_sources.size()):
		if host.sim.get_body_center(available_sources[i]["id"]).size()!=3:
			recovered+=1
			continue
		if wanted.is_valid() and not wanted.call(available_sources[i]):
			continue
		var source: Dictionary={"index":i,"name":recovery.source_name(i),"local":recovery.at_source_station(i),"station":float(available_sources[i].get("station_x",0.0)),"position":pos[0],"recovered_count":recovered}
		if source["local"]:
			return source
		if remote.is_empty() or absf(source["station"]-pos[0])<absf(remote["station"]-pos[0]):
			remote=source
	if not remote.is_empty():
		remote["recovered_count"]=recovered
	return remote

func focus_research_target(target: Dictionary) -> bool:
	if not research_available() or not target.has("lot") or not target.has("question_id") or not host.sim.get_research_samples().has(target["lot"]):
		return false
	for q in host.sim.get_research_questions(target["lot"]):
		if q["id"]==target["question_id"] and q["state"] in ["ready","blocked"]:
			research_lot=target["lot"]
			research_id=target["question_id"]
			research_message=""
			show_module("Research")
			question_picker.ensure_current_is_visible()
			var focus: Control=question_picker
			if press!=null and not press_button.disabled:
				focus=press_button
			elif not research_run.disabled:
				focus=research_run
			else:
				var live: Dictionary=target.duplicate()
				live["state"]=q["state"]
				live["reason"]=q["explanation"]
				match research_setup_step(live):
					"Thermal OFF (turn on)":
						if not research_circuit_buttons[3].disabled:
							focus=research_circuit_buttons[3]
					"Optics OFF (turn on)":
						if not research_circuit_buttons[0].disabled:
							focus=research_circuit_buttons[0]
					"Unfold arm", "Fit tool", "Remove tool":
						if not research_tool_button.disabled:
							focus=research_tool_button
					"Stage specimen for optical inspection":
						if not research_stage.disabled:
							focus=research_stage
					"Release":
						if not crusher_release.disabled:
							focus=crusher_release
					"Seat / test contacts":
						if not crusher_seat.disabled:
							focus=crusher_seat
					"250 N":
						if not crusher_low.disabled:
							focus=crusher_low
					"750 N":
						if not crusher_high.disabled:
							focus=crusher_high
					"1500 N":
						if not crusher_top.disabled:
							focus=crusher_top
			reveal(focus)
			return true
	return false

# Only name a known setup control when the native target is blocked and the
# corresponding observed setup is available. All other refusals stay visible
# in the native selected question; never advertise a guessed recipe.
const SET_UP := PurposeGuide.SET_UP
## What one press can do at once: nothing here takes time or uses material.
const QUICK_SETUP := {"Thermal OFF (turn on)":"thermal circuit on","Optics OFF (turn on)":"optics on",
	"Stage specimen for optical inspection":"specimen in view","Release":"fixture emptied","Seat / test contacts":"specimen in the fixture",
	"250 N":"250 N applied","750 N":"750 N applied","1500 N":"1500 N applied"}

## Every quick step the selected test still needs, in the order the card would ask for them.
## The test itself stays a separate press.
func set_up_experiment() -> void:
	var done: Array[String]=[]
	for i in 8:
		var row: Array=host.sim.get_research_questions(research_lot).filter(func(q): return q["id"]==research_id)
		if row.is_empty() or row[0]["state"]!="blocked":
			break
		var next:=research_setup_step({"state":"blocked","reason":row[0]["explanation"],"lot":research_lot,"question_id":research_id})
		var ok:=quick_setup(next,research_lot)
		if not ok:
			break
		done.append(QUICK_SETUP[next])
	research_message="Set up: %s."%", ".join(done) if not done.is_empty() else "The setup was refused. "+load_refusal(research_lot)
	refresh()

func quick_setup(next: String, lot: String) -> bool:
	match next:
		"Thermal OFF (turn on)": return host.set_survival_circuit(3,true)
		"Optics OFF (turn on)": return host.set_survival_circuit(0,true)
		"Stage specimen for optical inspection": return host.sim.stage_campaign_optics(lot)
		"Release": return host.sim.release_campaign_crusher()
		"Seat / test contacts": return host.sim.seat_campaign_crusher(lot)
		"250 N": return host.sim.set_campaign_crusher_load(1)
		"750 N": return host.sim.set_campaign_crusher_load(2)
		"1500 N": return host.sim.set_campaign_crusher_load(3)
	return false

const BY_HAND := "Do it by hand: every switch and tool"

## The big button: a whole stage of the goal, or the one test the player picked.
func press_once() -> void:
	if active_module!="Research" or press==null:
		return
	if press.active:
		if not host.sim.get_phase_cycle().is_empty():
			host.sim.release_campaign_crusher()
		press.stop("Stopped. What was finished is kept.")
		return
	if press_button.disabled:
		return
	press.start(research_lot,research_id,press.goal_here())
	press.advance(0.0)
	refresh()

func refresh_press(q: Dictionary) -> void:
	if press==null:
		return
	hunches.settle(rock_evidence)
	hunches.present(host.sim,research_lot,rock_evidence,press.active)
	var goal:=press.goal_here()
	if press.active:
		press_button.text="Stop"
		press_button.disabled=false
		press_note.text="Working: %s"%q.get("question","")
	else:
		press_button.text=OnePress.label(research_id,goal)
		press_button.disabled=not press.possible(q)
		press_note.text="This is done." if q.get("state")=="investigated" else OnePress.promise(research_id,goal) if not press_button.disabled else ""
	press_note.visible=not press_note.text.is_empty()
	press_log.text="\n".join(press.log) if press.cell.is_empty() and (press.active or press.lot==research_lot) else ""
	press_log.visible=not press_log.text.is_empty()

func research_setup_step(target: Dictionary) -> String:
	if target.get("state")!="blocked" or not research_available() or not host.integrated_awakening or host.sim.is_research_bench():
		return ""
	var lot: String=target.get("lot","")
	var p: Dictionary=host.survival_energy()
	var allocations: PackedFloat64Array=host.sim.get_power_allocations()
	var arm: Dictionary=host.sim.get_arm_state(0)
	var fixture: String=host.sim.get_campaign_crusher_lot()
	var idle: bool=host.sim.get_phase_cycle().is_empty()
	var tool_available: bool=recovery!=null and recovery.tool_change_allowed() and arm.get("deployed",false) and not arm.get("deploying",false) and not arm.get("stowing",false)
	var setup: Dictionary={
		"can_unfold":arm_folded(),
		"thermal_off":not p.is_empty() and not p.get("depleted",true) and allocations[3]<=0,
		"optics_off":not p.is_empty() and not p.get("depleted",true) and allocations[0]<=0,
		"can_stage":host.sim.can_stage_campaign_optics(lot),
		"can_fit_tool":tool_available and not arm.get("tool_attached",false),
		"can_remove_tool":tool_available and arm.get("tool_attached",false),
		"can_seat":fixture.is_empty() and host.sim.can_seat_campaign_crusher(lot),
		"can_load":idle and fixture==lot and host.sim.get_campaign_crusher_load_n()<=0,
		"can_top":idle and fixture==lot and lab_parts().get("strong_press",false) and stood_top(lot) and host.sim.get_campaign_crusher_load_n()<1500.0,
		"can_raise":idle and fixture==lot and host.sim.get_campaign_crusher_load_n()<750.0,
		"can_release":idle and not fixture.is_empty() and (fixture!=lot or host.sim.get_campaign_crusher_load_n()>0 or String(target.get("reason","")).to_lower().begins_with("release "))
	}
	return PurposeGuide.setup_control(target,setup)

func refresh_guidance() -> void:
	if guidance==null or not host.integrated_awakening:
		return
	var g:=guidance_state()
	card=g
	var project: Dictionary=g.get("suggested_project",{})
	# With the drive built, "Propulsion" goes on along the road to orbit, and the goal is called what it is by then.
	var led: bool=chosen_id=="propulsion" and not project.is_empty() and float(host.survival_energy().get("drive_force_n",0.0))>0.0
	for item in entries:
		if item["id"]==chosen_id and not led:
			project=item
			break
	var target: Dictionary=g.get("target",{})
	var setup: String=research_setup_step(target)
	if not target.is_empty() and (not setup.is_empty() or target.get("state")=="ready"):
		setup=OnePress.label(String(target.get("question_id","")),press.goal_of(g))
		g["one_press"]=true
		target.erase("stage")   # the count of single tests means nothing to a player now
		var stage:=OnePress.stage_of(String(target.get("question_id","")),press.goal_of(g))
		if setup!=OnePress.SINGLE and PlanStages.STAGES.has(stage):
			target["purpose"]=PlanStages.STAGES[stage][2]
			var hunt:=PartNeeds.hunt(press.goal_of(g),latest_snapshot.get("campaign_research",[])) if stage in ["look","part","glass"] else ""
			if not hunt.is_empty():
				target["purpose"]=hunt
	aim_at(g)
	needed_lot=String(target.get("lot",""))
	needed_step=String(g.get("control",""))
	drive_goal=g.get("to",Vector2.INF)
	build_goal=building_wanted(g)
	if not build_goal.is_empty():
		g["where"]=building_place(build_goal)
	guidance.text=PurposeGuide.describe(g,project,not chosen_id.is_empty() and not led,setup)
	if not goal_closed.is_empty():
		guidance.text=goal_closed+"\n"+guidance.text
	guidance.text=Plain.tidy(guidance.text)
	guidance.tooltip_text=String(target.get("reason",""))
	guidance_button.text=g["label"]
	guidance_button.disabled=not g["enabled"]
	guidance_card.offer_leave(Planner.optional(chosen_id),not way_back_to().is_empty())
	crossroads.present(String(g.get("choice","")),active_module=="Ship")
	guidance_card.tooltip_text=guidance.tooltip_text
	var out_of_rock:=idle_miner_hint()
	guidance_card.also=(JOSE_HINT+("\n"+out_of_rock if not out_of_rock.is_empty() else "")) if jose_can_help(g) else workers_hint()
	guidance_card.also_urgent=not out_of_rock.is_empty()
	guidance_card.brief=active_module!="Ship"
	guidance_card.present()
	guidance_button.tooltip_text=String(g.get("target",{}).get("reason",""))

## The rock the guide asks for is also the one G picks up from the eye, until the
## player chooses another.
func aim_at(g: Dictionary) -> void:
	var wanted:=int(g.get("index",-1)) if g.get("module","")=="goal_recovery" else -1
	if wanted<0 or recovery==null or recovery.state!="idle" or recovery.selected==wanted or recovery.hand_pick==recovery.selected:
		return
	recovery.select_source(wanted)
	recovery.hand_pick=-1

## The building NEXT is working towards, as an entry of CrashSite.BUILDINGS, or empty.
var build_goal: Dictionary = {}
func building_wanted(g: Dictionary) -> Dictionary:
	if recovery==null or not recovery.optical_online():
		return {}
	for site in CrashSite.BUILDINGS:
		if String(g.get("advice",{}).get("control",""))==site["button"] or String(g.get("text","")).contains(site["job"]):
			return site if host.sim.get_body_center(site["id"]).is_empty() else {}
	return {}

## The building whose place is marked: the one NEXT wants, else the next one there is.
func planned_building() -> Dictionary:
	if recovery==null or not recovery.optical_online() or not host.sim.has_method("get_station"):
		return {}
	if not build_goal.is_empty() and host.sim.get_body_center(build_goal["id"]).is_empty():
		return build_goal
	return CrashSite.next_building(host.sim)

## Where a building will stand, seen from the probe as it is parked now.
func building_place(site: Dictionary) -> String:
	var at: PackedFloat64Array=host.sim.get_position()
	var way:=Vector2(float(site["native"][0])-at[0],float(site["native"][1])-at[1])
	var turn:=SurveyNavigation.bearing(way,recovery.heading())
	var side:="ahead" if absf(turn)<10.0 else "behind you" if absf(turn)>135.0 else ("ahead and to the %s" if absf(turn)<70.0 else "to the %s")%("right" if turn>0.0 else "left")
	return "The %s goes at the crash site, %.0f m %s. You do not pick the spot: the arm builds it there, and it is marked in the camera view."%[String(site["name"]).to_lower(),way.length(),side]

const JOSE_HINT := "José can drive this: press J in the optical view."

## A miner that stands still for want of rock is said whatever else is on offer.
func idle_miner_hint() -> String:
	if workers==null or recovery==null or host.worker_view==null or not host.flying_free.is_empty() or recovery.departure_info().get("flying",false):
		return ""
	var team: Array=host.sim.get_team()["members"] if host.sim.has_method("get_team") else []
	for id in host.worker_view.built():
		var miner: Dictionary=host.sim.get_bot(id) if id in workers.MINERS else {}
		if not miner.is_empty() and not id in team and not miner["working"] and not rock_left(String(miner["outcrop_id"])):
			return "The %s has used up its rock for today. On the Workers screen, send it to another one, or drive it to a new one yourself."%String(host.worker_view.NAMES[id]).to_lower()
	return ""

## What the workers could do meanwhile. The next step stands on its own; this is only an offer.
func workers_hint() -> String:
	var center:=center_hint()
	var other:=other_hint()
	return other if center.is_empty() else center if other.is_empty() else center+"\n"+other

## What the control center could do next (docs/CONTROL_CENTER_MK1.md).
func center_hint() -> String:
	var up: Dictionary=host.sim.get_works() if host.sim!=null and host.sim.has_method("get_works") else {}
	if up.is_empty() or String(up["making"])=="center":
		return ""
	var c: Dictionary=up["center"]
	if int(c["level"])==0:
		return "Your dock can carry a control center: a room from which you steer the workers you left at the crash site, and make everything here better. K shows it."
	var hub: Dictionary=up["station"]
	if String(hub["adrift"])!="" and float(hub["tow_share"])<0.0:
		return "A new part of your station waits outside the dock. K, and bring it to its place."
	if String(up["making"])=="" and hub["blockers"].values().has(""):
		return "Your station has an open place, and the dock has what a module takes. K, to choose one."
	if String(c["study"])=="" and c["programs"].any(func(p): return String(p["blocker"]).is_empty()):
		return "The control center has nothing to work out. K opens it."
	return ""

func other_hint() -> String:
	var up: Dictionary=host.sim.get_works() if host.sim!=null and host.sim.has_method("get_works") else {}
	if not up.is_empty() and up["engine"] and String(up["making"])!="factory":
		if not up["factory"]["built"]:
			return "The dock can have a factory hall that keeps a fleet for you. It is on the Workers screen."
		if not up["factory"]["working"]:
			return "The factory waits for its list. It is on the Workers screen."
		var yard: Dictionary=host.sim.get_yard() if host.sim.has_method("get_yard") else {}
		if not yard.is_empty() and not yard["whole"] and String(yard["making"])=="" and String(yard["next"])=="":
			return "The yard waits for an order: a ship far larger than you, part by part. Y opens it." if yard["bot"] else "With the hall's tools a builder bot can put together a ship far larger than you. Y opens the shipyard."
	if workers==null or recovery==null or host.worker_view==null or not host.flying_free.is_empty() or recovery.departure_info().get("flying",false):
		return ""
	var there: Array=host.worker_view.built()
	var team: Array=host.sim.get_team()["members"] if host.sim.has_method("get_team") else []
	var stuck:=idle_miner_hint()
	if not stuck.is_empty():
		return stuck
	var spare:=salvage_hint()
	if not spare.is_empty():
		return spare
	if not there.is_empty() and host.worker_view.last=="" and host.eye_online:
		return "You can drive your workers. In the optical view, press Q to see through the first one."
	if workers.MINERS.all(func(id): return id in there) and team.is_empty():
		return "Your two mining bots can work down one list as a team. Set it up on the Workers screen."
	if not workers.FLYER in there and workers.TENDER in there and recovery.part_wanted(workers.FLYER_PART):
		return "8 kg of the wreck's metal makes a flyer that finds rocks from the air. Cast it in Recovery, under Salvage."
	return ""

## The basin place the guide is sending the player to, for José. "home" is the crash site.
func jose_can_help(g: Dictionary) -> bool:
	return recovery!=null and g.has("jose") and host.eye_online and not recovery.jose_engaged and recovery.jose_refusal(recovery.jose_places()[jose_choice(g)]).is_empty()

func jose_choice(g: Dictionary) -> int:
	return maxi(0,recovery.jose_index(String(g.get("jose","home"))))

## J in the optical view: hand José the drive the guide asks for, or choose a place for him.
func ask_jose() -> void:
	if recovery.jose_engaged:
		recovery.jose_cancel("You took the wheel back.")
		return
	var g:=guidance_state()
	if jose_can_help(g):
		recovery.select_jose_place(jose_choice(g))
		recovery.toggle_jose()
		return
	menu.show()
	show_module("Recovery")
	recovery.refresh()
	reveal(recovery.jose_picker)

func follow_guidance() -> void:
	goal_closed=""
	refresh()
	var g:=guidance_state()
	if not g["enabled"]:
		return
	match g["module"]:
		"eye":
			if host.route_optical_power(true) and host.eye_online:
				menu.hide()
		"view":
			if host.set_work_view(true):
				menu.hide()
		"goal_research":
			focus_research_target(g["target"])
		"cell_step":
			open_cell_step(g["step"])
		"fix_it_step":
			open_fix_it_advice(g["advice"])
		"look":
			if host.set_work_view(false):
				menu.hide()
		"choice":
			show_module("Ship")
			refresh_guidance()
			if crossroads.visible:
				reveal(crossroads.first_button())
		"power_step":
			show_module("Power")
			reveal(get(g["button"]))
		"arm_step":
			show_module("Research")
			reveal(research_tool_button)
		"release_fixture":
			show_module("Research")
			reveal(crusher_release)
		"goal_recovery":
			show_module("Recovery")
			recovery.select_source(g["index"])
			reveal(recovery.action)
		"Research":
			if active_module != "Research" and recovery != null and recovery.delivered():
				recovery.inspect_delivery()
			else:
				show_module("Research")
		_:
			show_module(g["module"])
			if g.has("place"):
				recovery.select_jose_place(g["place"])
				reveal(recovery.jose_button)
			elif g["module"]=="Power":
				reveal(power_screen.to_target if "Recharge" in String(g.get("control","")) else cpu_button)
			elif g["module"]=="Recovery" and "Recharge" in String(g.get("control","")):
				reveal(recovery.recharge_target_button)
			elif g["module"]=="Recovery" and "Acquire" in String(g.get("control","")):
				reveal(recovery.action)
	refresh_guidance()

const SURFACE_PAGES := ["Fix_It", "Recovery", "Map", "Research", "Engineering"]
func refresh_navigation() -> void:
	if ship == null or recovery == null:
		return
	var orbital := bool(recovery.departure_info().get("in_orbit", false))
	if not orbital:
		ship.surface_toggle.set_pressed_no_signal(false)
	for button in module_tabs.get_children():
		var page: String = button.get_meta("module", "")
		if page in SURFACE_PAGES:
			button.visible = not orbital or ship.surface_toggle.button_pressed or page == active_module
		elif page == "Workers":
			button.text = "Fleet" if orbital else "Workers"

func refresh_module() -> void:
	refresh_navigation()
	# The next step is read off Recovery's buttons, whatever screen is open, so
	# they are brought up to date first. Otherwise the card is one look behind.
	if recovery!=null and (menu.visible or active_module=="Recovery"):
		recovery.refresh()
	refresh_guidance()
	backdrop.show_scene(host.feed.get_texture(), host.eye_online)
	refresh_process_view()
	refresh_survival_buttons()
	if active_module == "Research":
		refresh_research()
	elif active_module == "Fix_It" and fix_it != null:
		fix_it.refresh()
	elif active_module == "Workers" and workers != null:
		workers.refresh()
	elif active_module == "Ship" and ship != null:
		ship.present(latest_snapshot)
	elif active_module == "Map" and map_screen != null:
		map_screen.refresh()
	elif active_module == "Saves" and saves != null:
		saves.refresh()
	elif active_module == "Together" and together != null:
		together.refresh()
	elif active_module not in ["Recovery", "Engineering", "Observe", "Hardware"]:
		data_label.text = module_text(active_module, latest_snapshot)
		if active_module=="Materials":
			present_materials(latest_snapshot)
		else:
			var power: Dictionary=latest_snapshot.get("survival_energy",{}) if active_module=="Power" else {}
			power_screen.present(power)
			# The screen shows the budget; below it stays what the drive reports.
			health.present(latest_snapshot.get("integrity", {}))
			if active_module == "Knowledge":
				rock_book.hunches=hunches.record()
				rock_book.present(latest_snapshot, map_screen.collect() if map_screen != null and host.eye_online else [])
			if active_module != "Diagnostics":
				data_view.present(data_label.text if power.is_empty() else "GROUND DRIVE\n\n"+data_label.text.substr(data_label.text.find("Ground drive:")))

func present_materials(s: Dictionary) -> void:
	var physical: Array=s.get("campaign_research",[]).filter(func(r): return r.get("provenance")=="physical intake receipt")
	var store: Array[String]=["In storage: %s of %s."%[number_text(s.get("stored_kg"),1.0,"kg"),number_text(s.get("storage_capacity_kg"),1.0,"kg")]]
	for rock in s.get("bulk_rock",[]):
		if float(rock.get("stock_kg",0.0))+float(rock.get("cached_kg",0.0))<=0.0:
			continue
		store.append("%s: %.1f kg in storage, %.1f kg in the cache."%[Plain.place(String(rock["source"]),String(rock["label"])),float(rock.get("stock_kg",0.0)),float(rock.get("cached_kg",0.0))])
	if not String(s.get("drill_bit","")).is_empty():
		store.append("Drill bit: ground from %s."%Plain.lot(String(s["drill_bit"])))
	var with_cache:=s.duplicate(false)
	if host.sim.has_method("get_cache"):
		var cache: Dictionary=host.sim.get_cache(CrashSite.CACHE["id"])
		with_cache["cache_kg"]=cache.get("stored_kg",0.0)
		with_cache["cache_capacity_kg"]=cache.get("capacity_kg",0.0)
	ItemPictures.set_colour(int(s.get("colour_filters",{}).get("bands",[]).size())>=2)
	material_browser.show_stores(with_cache)
	material_browser.present(physical,host.sim.get_research_observations() if research_available() else [],"  ".join(store))

## From a row in Materials to the same specimen in Research.
func test_specimen(lot: String) -> void:
	if research_available() and host.sim.get_research_samples().has(lot):
		research_lot=lot
		research_message=""
	show_module("Research")
	refresh()

## The probe and its parts first; the drawing and the mounts are behind a button.
func show_hardware() -> void:
	var here := active_module == "Hardware"
	var details: bool = here and (upgrade_gallery == null or upgrade_gallery.details_open())
	hardware_view.visible = details
	if probe_plan != null:
		probe_plan.visible = details
	if upgrade_gallery != null:
		upgrade_gallery.visible = here
		upgrade_gallery.size_flags_vertical = Control.SIZE_FILL if details else Control.SIZE_EXPAND_FILL

func refresh_process_view() -> void:
	if upgrade_gallery != null:
		upgrade_gallery.present(menu.visible and active_module == "Hardware")
	if hardware_view != null:
		var inspect_hardware := menu.visible and active_module=="Hardware"
		var online: bool = inspect_hardware and host.ready_for_boot and host.sim != null and not host.sim.is_research_bench() and host.eye_online and host.eligible(host.sim.get_stored_energy_j(),host.sim.get_power_allocations(),host.sim.get_integrity())
		hardware_view.present(inspect_hardware,online)
		# Looked at on every screen, so a part gained on another one is noticed, but
		# only once a second: near the furnace the native answer plans arm paths.
		if probe_plan != null and Time.get_ticks_msec() >= plan_due and (inspect_hardware or host.ready_for_boot and host.sim != null):
			plan_due = Time.get_ticks_msec() + 1000
			probe_plan.present(host)
	if process_view == null:
		return
	# A test is shown while it runs, whichever screen is open: the rail has its picture.
	var enabled: bool = menu.visible and (active_module == "Observe" or host.sim != null and host.ready_for_boot and host.sim.has_method("get_phase_cycle") and not host.sim.get_phase_cycle().is_empty())
	if not enabled or not host.ready_for_boot or host.sim == null or not host.sim.has_method("get_phase_cycle"):
		process_view.present(enabled,false,{})
		return
	# Recheck the native power and integrity gate, not a cached UI flag.
	var online: bool = host.eye_online and host.eligible(host.sim.get_stored_energy_j(),host.sim.get_power_allocations(),host.sim.get_integrity())
	var phase: Dictionary=host.sim.get_phase_cycle() if online else {}
	var cell: Dictionary={}
	var specimen: Dictionary={}
	if online and phase.is_empty() and not observed_specimen_lot.is_empty():
		specimen=specimen_receipt(observed_specimen_lot)
		if specimen.is_empty():
			process_view.clear_view("Specimen proxy unavailable. Return to Research to select a retained measured specimen.")
			return
		process_view.present(true,online,phase,{},specimen)
		return
	# Active experiments take precedence; use only a fresh native receipt, not cached UI data.
	if online and phase.is_empty() and cell_lab!=null and not host.sim.is_research_bench() and host.sim.has_method("get_test_cells"):
		var selected: String=cell_lab._selected_text(cell_lab.cell_picker)
		for record in host.sim.get_test_cells():
			if record.get("lot")==selected:
				cell=record
				break
	if not phase.is_empty():
		observed_due=true
	elif online and not host.sim.is_research_bench():
		if observed_due and not observed_test.has("asked"):
			observed_test=newest_test()
			observed_due=false
		if not observed_test.is_empty() and (observed_test.has("asked") or int(observed_test["row"]["tick"])>cell_news(cell)):
			process_view.present_test(observed_test["record"],observed_test["row"])
			return
	process_view.present(true,online,phase,cell)

func newest_test() -> Dictionary:
	var best: Dictionary={}
	var rows: Array=host.sim.get_research_observations()
	for record in host.sim.get_research_knowledge():
		if not record.has("lot"):
			continue
		for row in LabReports.rows_for(record,rows):
			if best.is_empty() or int(row.get("tick",0))>=int(best["row"]["tick"]):
				best={"record":record,"row":row}
	return best

## When a cell last had news. Packing and installing leave no tick of their own,
## so a record that differs from the one shown before counts as new.
func cell_news(cell: Dictionary) -> int:
	var tick:=newest_tick(cell)
	if cell.is_empty():
		return tick
	var before: Array=seen_cells.get(cell["lot"],[cell.hash(),-1])
	var changed: int=before[1] if before[0]==cell.hash() else int(newest_test().get("row",{}).get("tick",-1))
	seen_cells[cell["lot"]]=[cell.hash(),changed]
	return maxi(tick,changed)

static func newest_tick(record: Dictionary) -> int:
	var newest:=-1
	for key in record:
		if String(key).ends_with("_tick"):
			newest=maxi(newest,int(record[key]))
	return newest

## Materials asks for the picture that belongs to one report.
func show_test_picture(lot: String,test: String,tick: int) -> void:
	for record in host.sim.get_research_knowledge():
		if record.get("lot","")==lot:
			for row in LabReports.rows_for(record,host.sim.get_research_observations()):
				if row["test"]==test and int(row.get("tick",0))==tick:
					show_module("Observe")
					observed_test={"record":record,"row":row,"asked":true}
					refresh_process_view()
					return

## Focus the control a step names and bring it to the middle of the panel.
## The module just opened, so its rows only get their final places on the next
## frame.
## A bright frame that pulses round the control the guide means, then fades.
func glow(control: Control) -> void:
	var frame:=Panel.new()
	var line:=Look.box(Color(Look.AMBER,0.12),0,0,6,Look.AMBER)
	line.set_border_width_all(3)
	line.shadow_color=Color(Look.AMBER,0.55)
	line.shadow_size=9
	frame.add_theme_stylebox_override("panel",line)
	frame.mouse_filter=Control.MOUSE_FILTER_IGNORE
	control.add_child(frame)
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT,Control.PRESET_MODE_MINSIZE,-4)
	var pulse:=frame.create_tween()
	for i in 4:
		pulse.tween_property(frame,"modulate:a",0.35,0.45)
		pulse.tween_property(frame,"modulate:a",1.0,0.45)
	pulse.tween_property(frame,"modulate:a",0.0,0.6)
	pulse.tween_callback(frame.queue_free)

func reveal(control: Control) -> void:
	if by_hand!=null and by_hand.is_ancestor_of(control):
		by_hand_toggle.button_pressed=true
	if control is Button:
		glow(control)
	if not (control is Button and control.disabled):
		control.grab_focus()
	await get_tree().process_frame
	if not is_instance_valid(control):
		return   # the page made its buttons anew meanwhile
	centre(control)
	# A page that only just opened may still be settling; look once more. A player
	# who has started to scroll by then is left alone.
	var left_at:=module_scroll.scroll_vertical
	await get_tree().process_frame
	if module_scroll.scroll_vertical==left_at and is_instance_valid(control):
		centre(control)

func centre(control: Control) -> void:
	if is_instance_valid(control) and control.is_visible_in_tree() and module_scroll.is_ancestor_of(control):
		module_scroll.scroll_vertical+=int(control.get_global_rect().get_center().y-module_scroll.get_global_rect().get_center().y)

## Navigation only: opens the screen for one piece of advice and focuses its
## control. The optical feed is the one direct action, as on the guide button.
func open_fix_it_advice(item: Dictionary) -> void:
	match String(item["module"]):
		"eye":
			if host.route_optical_power(true) and host.eye_online:
				refresh()
			return
		"goal_research":
			if not focus_research_target(item["target"]):
				show_module("Research")
			return
	show_module(String(item["module"]))
	if item.has("project"):
		for i in entries.size():
			if entries[i]["id"]==item["project"]:
				inspect_index(i)
	var control: Variant=recovery_control(String(item["control"])) if item["module"]=="Recovery" and not String(item["control"]).is_empty() else null
	if item["id"]=="specimen" or item["id"]=="portion":
		control=recovery.action
	if control is Control:
		# The control may sit in a Recovery section the player folded away.
		var above: Node=control.get_parent()
		while above!=null and above!=recovery:
			if above is FoldableContainer:
				above.folded=false
			above=above.get_parent()
	if control is Control and control.is_visible_in_tree():
		reveal(control)

## Surveyed crags with a tint, as the survey words it ("pale, tinted green").
static func tinted_glass(found: Array) -> Array:
	var out := []
	for site in found:
		var at := String(site["appearance"]).find("tinted ")
		if at >= 0:
			out.append({"name":CrashSite.rock_name(site["id"]), "band":String(site["appearance"]).substr(at + 7)})
	return out

func research_available() -> bool:
	return host.ready_for_boot and host.sim != null and host.sim.has_method("get_research_samples") and host.sim.has_method("get_research_questions") and host.sim.has_method("get_research_observations") and host.sim.has_method("run_research_question") and host.sim.has_method("is_research_bench")

func refresh_research_controls() -> void:
	var power: Dictionary = latest_snapshot.get("survival_energy",{})
	var online: bool = research_available() and not power.is_empty()
	research_power_row.visible=online
	research_work_bar.visible=online
	research_power_feedback.visible=online
	research_work_label.visible=online
	if not online:
		return
	var allocation: PackedFloat64Array=host.sim.get_power_allocations()
	for pair in [[2,"CPU"],[0,"Optics"],[3,"Thermal"]]:
		var circuit: int=pair[0]
		var button: Button=research_circuit_buttons[circuit]
		var energized: bool=allocation[circuit]>0.0
		button.text="%s %s · %.0f W"%[pair[1],"ON" if energized else "OFF",allocation[circuit]]
		button.tooltip_text="Click to switch %s %s."%[pair[1],"off" if energized else "on"]
		button.disabled=not energized and power["depleted"]
		button.add_theme_color_override("font_color",Look.ICE if energized else Look.AMBER)
	var arm: Dictionary=host.sim.get_arm_state(0)
	var attached: bool=arm.get("tool_attached",false)
	research_tool_button.text="Unfold arm" if arm_folded() else "Remove tool" if attached else "Fit tool"
	research_tool_button.disabled=recovery==null or not recovery.tool_change_allowed()
	research_tool_button.tooltip_text="Release the fixture, finish physical intake/active work, and power optics before changing the tool."
	research_work_bar.max_value=power["capacity_j"]
	research_work_bar.value=power["reserve_j"]
	research_work_label.text=ResearchEnergy.base_text(power)

func toggle_research_circuit(circuit: int) -> void:
	if active_module!="Research" or not research_available() or not research_circuit_buttons.has(circuit) or research_circuit_buttons[circuit].disabled:
		return
	var accepted: bool=host.set_survival_circuit(circuit,host.sim.get_power_allocations()[circuit]<=0.0)
	research_power_feedback.text="Circuit updated." if accepted else host.last_command

# Driving folds the arms. The fixture needs the port arm back out.
func arm_folded() -> bool:
	var arm: Dictionary=host.sim.get_arm_state(0)
	return not arm.get("deployed",false) and not arm.get("deploying",false) and not arm.get("stowing",false)

func toggle_research_tool() -> void:
	if active_module!="Research" or research_tool_button.disabled:
		return
	if arm_folded():
		research_power_feedback.text="Unfolding the port arm." if host.sim.toggle_arm(0) else "The port arm cannot unfold here: stop on level ground first."
		refresh()
		return
	recovery.fit_tool()
	research_power_feedback.text=recovery.message
	refresh()

func refresh_research() -> void:
	refresh_research_controls()
	if cell_lab != null:
		cell_lab.refresh()
	research_rows.clear()
	crusher_status.text = ""
	research_journal.text = ""
	specimen_summary.text="SPECIMEN // No acquired material to examine."
	specimen_next_id=""
	# Switched off only when there is nothing to run. Switching a button off and
	# on again in one refresh drops a click that is half way through, so it had
	# to be pressed twice (playtest report 9).
	if not research_available() or host.sim.get_research_samples().is_empty():
		load_row.hide()
		load_note.hide()
		for button in [specimen_next,research_run,research_stage,crusher_seat,crusher_low,crusher_high,crusher_top,crusher_release]:
			button.disabled=true
	if not research_available():
		sample_picker.clear()
		piece_row.hide()
		sample_identity.hide()
		question_picker.clear()
		displayed_research_ids.clear()
		refresh_comparison([])
		specimen_view_button.disabled=true
		method_reference.text=""
		method_reference.hide()
		xrf_spectrum.present({})
		present_xrf_report({})
		research_info.text = "Native research interface unavailable."
		return
	var samples: PackedStringArray = host.sim.get_research_samples()
	if samples.is_empty():
		sample_picker.clear()
		piece_row.hide()
		sample_identity.hide()
		question_picker.clear()
		displayed_research_ids.clear()
		refresh_comparison([])
		specimen_view_button.disabled=true
		method_reference.text=""
		method_reference.hide()
		xrf_spectrum.present({})
		present_xrf_report({})
		research_info.text = "No acquired research samples. Restore a manipulator and acquire a sample first. Acquire a physical specimen before investigating it."
		return
	var selected := samples.find(research_lot)
	if selected < 0:
		selected = 0
		research_lot = samples[0]
		research_id = ""
	list_samples(samples)
	selected=sample_lots.find(research_lot)
	sample_picture.texture=ItemPictures.of(Identity.rock_of(research_lot))
	refresh_loading(sample_lots)
	sample_identity.visible=not host.sim.is_research_bench() and rock_evidence.has(Identity.rock_of(research_lot))
	if sample_identity.visible:
		sample_identity.text=Identity.describe(Identity.rock_of(research_lot),rock_evidence[Identity.rock_of(research_lot)])
	if sample_picker.selected!=selected:
		sample_picker.select(selected)
	research_stage.disabled = not host.sim.has_method("can_stage_campaign_optics") or not host.sim.can_stage_campaign_optics(research_lot)
	if host.sim.has_method("get_campaign_crusher_lot"):
		var seated: String = host.sim.get_campaign_crusher_lot()
		crusher_seat.disabled = not seated.is_empty() or not host.sim.can_seat_campaign_crusher(research_lot)
		crusher_low.disabled = seated != research_lot
		crusher_high.disabled = seated != research_lot
		crusher_top.disabled = seated != research_lot
		crusher_top.visible = bool(lab_parts().get("strong_press", false))
		crusher_release.disabled = seated.is_empty()
		crusher_status.text = "Fixture: %s | %.0f N" % ["empty" if seated.is_empty() else Plain.lot(seated), host.sim.get_campaign_crusher_load_n()]
		if host.sim.has_method("get_phase_cycle"):
			var cycle: Dictionary = host.sim.get_phase_cycle()
			if not cycle.is_empty():
				if not cycle.has("temperature_k"):
					crusher_status.text = "%s | %s | %.1f%% work | %.1f J" % [Plain.lot(cycle["lot"]),cycle["state"],100.0*cycle["work_fraction"],cycle["input_j"]]
				else:
					crusher_status.text = "%s (%s): %s | %.2f K | %.1f%% liquid | %.1f J" % [Plain.lot(cycle["lot"]),cycle["operation"],cycle["state"],cycle["temperature_k"],100.0*cycle["liquid_fraction"],cycle["input_j"]]
				crusher_low.disabled = true
				crusher_high.disabled = true
				crusher_top.disabled = true
				crusher_release.text = "Abort" if not cycle.has("temperature_k") else "Abort / cool"
			else:
				crusher_release.text = "Release"
	research_rows = host.sim.get_research_questions(research_lot)
	var selected_question := -1
	var ids: PackedStringArray=[]
	for q in research_rows:
		ids.append(String(q["id"]))
	var rebuild: bool=ids!=displayed_research_ids or question_picker.item_count!=ids.size()
	if rebuild:
		question_picker.clear()
		displayed_research_ids=ids
	# Finished steps first, so an unlock in the same refresh can name its cause.
	var lot_seen:=false
	for q in research_rows:
		var seen_key: String=research_lot+":"+String(q["id"])
		lot_seen=lot_seen or seen_question_states.has(seen_key)
		if Unlock.is_completion(String(seen_question_states.get(seen_key,"")),String(q["state"])):
			last_completed[research_lot]=String(q["question"])
	for i in research_rows.size():
		var q: Dictionary = research_rows[i]
		var key: String=research_lot+":"+String(q["id"])
		var old_state: String=seen_question_states.get(key,"")
		var first_ready: bool=q["state"]=="ready" and not ever_ready.has(key) and last_completed.has(research_lot)
		if q["state"]=="ready":
			ever_ready[key]=true
		if Unlock.is_unlock(old_state,String(q["state"]),lot_seen,first_ready):
			unlock_seq+=1
			newly_ready_questions[key]=unlock_seq
			unlock_causes[key]=String(last_completed.get(research_lot,""))
		elif q["state"]=="investigated":
			newly_ready_questions.erase(key)
			unlock_causes.erase(key)
		seen_question_states[key]=q["state"]
		var label: String=("NEW • " if newly_ready_questions.has(key) else "")+"[%s] %s" % [q["state"],q["question"]]
		if rebuild:
			question_picker.add_item(label)
		elif question_picker.get_item_text(i)!=label:
			question_picker.set_item_text(i,label)
		var state: String=q["state"]
		question_picker.set_item_custom_fg_color(i,Planner.status_color(state))
		question_picker.set_item_tooltip(i,label+"\n"+String(q["explanation"]))
		if q["id"] == research_id:
			selected_question = i
	refresh_unlock_notice()
	if selected_question < 0 and not research_rows.is_empty():
		selected_question = 0
	if selected_question >= 0:
		if not question_picker.is_selected(selected_question):
			question_picker.select(selected_question)
		pick_question(selected_question)
	else:
		method_reference.text=""
		method_reference.hide()
		xrf_spectrum.present({})
		present_xrf_report({})
		research_info.text = "No research questions for this sample."
		research_run.disabled = true
	var entries_text: Array[String] = ["SCIENTIFIC KNOWLEDGE | Acquisition and evidence"]
	if host.sim.has_method("get_research_knowledge"):
		for record in host.sim.get_research_knowledge():
			if record["lot"] != research_lot:
				continue
			entries_text.append("Source: %s | %d observations | %.0f J" % [record["provenance"], record["observation_count"], record["experiment_energy_j"]])
			if record.has("source_body_id"):
				var pos: PackedFloat64Array = record["collection_position_m"]
				entries_text.append("Body: %s | World XYZ (m): %.3f, %.3f, %.3f" % [record["source_body_id"], pos[0], pos[1], pos[2]])
				entries_text.append("Collected: %.3f kg | %s arm | Grasp tick %d | Delivery tick %d" % [record["collected_mass_kg"], "port" if record["collection_arm"] == 0 else "starboard", record["grasp_tick"], record["delivery_tick"]])
			entries_text.append("Optics: " + str(record.get("optical_observation", "not investigated")))
			if record.has("no_fracture_at_n"):
				entries_text.append("No fracture observed at %.0f N (tested conditions only)" % record["no_fracture_at_n"])
			if record.has("fracture_at_n"):
				entries_text.append("Fracture observed at %.0f N | fragments: %s" % [record["fracture_at_n"], record["fragment_lot"]])
			if record.has("resistance_ohm"):
				entries_text.append("Electrical: %.3f ohm at %.1f V | %.6f A; two-terminal screening, not bulk conductivity." % [record["resistance_ohm"],record["test_voltage_v"],record["current_a"]])
			if record.has("drive_force_proxy_n"):
				entries_text.append("Actuator force proxy: %.0f N | %s" % [record["drive_force_proxy_n"],"PASS" if record["drive_force_proxy_n"]>=125 else "FAIL"])
			if record.get("drive_installed",false):
				entries_text.append("Ground drive installed; bounded mobility trial enabled. Flight remains locked.")
			if record.has("pv_loaded_voltage_v"):
				entries_text.append("PV screening: dark 0 V | 1000 W/m² at 10 ohm: %.2f V, %.3f A" % [record["pv_loaded_voltage_v"],record["pv_loaded_current_a"]])
			if record.has("collector_lot"):
				entries_text.append("Collector: %s | %.6f kg" % [record["collector_lot"],record["collector_mass_kg"]])
			if record.has("collector_peak_w"):
				entries_text.append("Collector load QC: %.3f W at reference light | %s" % [record["collector_peak_w"],"PASS" if record["collector_peak_w"]>0 else "FAIL"])
			if record.get("collector_installed",false):
				entries_text.append("Solar collector installed; native generation enabled.")
			if record.has("xrf_install_tick"):
				entries_text.append("XRF prototype installed | 500 J | abstract module, no elemental evidence yet.")
			if record.has("xrf_calibration_tick"):
				entries_text.append("XRF energy-axis reference check: Fe 6.40 keV / Cu 8.05 keV | 100 J | synthetic reference, not concentration calibration.")
			if record.has("xrf_scan_tick"):
				entries_text.append("XRF (X-ray fluorescence spectroscopy) | "+String(record["xrf_scan_scope"])+" | 150 J | historical diagnostic channel counts")
				for peak in record["xrf_channels"]:
					entries_text.append("%s %.2f keV: %d modeled counts"%[peak["element"],peak["energy_kev"],peak["counts"]])
				entries_text.append("No concentrations or compound identity established. Unmodeled elements remain UNKNOWN.")
			if record.get("fragment_screen_installed",false):
				entries_text.append("Sieve for crushed rock installed; QC-passed conductor committed to fixture.")
			if record.has("fragment_screen_tick"):
				entries_text.append("Fragment classification: %.6f kg feed = %.6f kg fine + %.6f kg coarse | 50 J | modeled size classes, composition unknown."%[record["fragment_screen_feed_kg"],record["fragment_fine_kg"],record["fragment_coarse_kg"]])
				entries_text.append("Stored outputs: "+String(record["fragment_fine_lot"])+" / "+String(record["fragment_coarse_lot"]))
				for fraction in ["fine","coarse"]:
					var value: Variant=record.get(fraction+"_resistance_ohm")
					entries_text.append("%s fraction resistance (1 V contact proxy): %s"%[fraction.capitalize(),"%.3f ohm"%value if record.has(fraction+"_electrical_tick") and (value is float or value is int) else "UNKNOWN"])
				entries_text.append("Packed-bed contact measurements do not establish bulk conductivity or composition.")
				for fraction in ["fine","coarse"]:
					var rise: Variant=record.get(fraction+"_rise_k")
					entries_text.append("%s fraction heat response (10 J pulse): %s"%[fraction.capitalize(),"%.6f K"%rise if record.has(fraction+"_thermal_tick") and (rise is float or rise is int) else "UNKNOWN"])
				entries_text.append("Temperature rise depends on mass and apparent thermal response; no intrinsic heat capacity or composition established.")
				entries_text.append(ProcessObservation.fraction_analysis_text(record))
				for fraction in ["fine","coarse"]:
					if record.has(fraction+"_compact_tick"):
						var coupon_resistance: Variant=record.get(fraction+"_coupon_resistance_ohm")
						var tested: bool=record.has(fraction+"_coupon_electrical_tick") and (coupon_resistance is float or coupon_resistance is int)
						entries_text.append("%s coupon: %s | %.6f kg banked | 100 J. Prior fraction measurements are historical; %s"%[fraction.capitalize(),record[fraction+"_coupon_lot"],host.sim.get_inventory_kg(record[fraction+"_coupon_lot"]),"coupon contact resistance %.3f ohm (1 V proxy); other properties UNKNOWN."%coupon_resistance if tested else "coupon properties UNKNOWN."])

				var comparison: String=ProcessObservation.coupon_comparison_text(record)
				if not comparison.is_empty():
					entries_text.append(comparison)
			if record.get("metrology_installed",false):
				entries_text.append("Metrology attachment installed; conductor consumed into fixture.")
			if record.has("volume_proxy_cm3"):
				entries_text.append("Metrology: %.0f cm³ sphere proxy | %.1f kg/m³ apparent density. Composition and grain density unknown." % [record["volume_proxy_cm3"],record["density_proxy_kg_m3"]])
			if record.has("bias_pulse_tick"):
				entries_text.append("Electrochemical precursor: +/-%.1f V | %.1f / %.1f microA | %.1f mV relaxation | %.0f J at tick %d." % [record["bias_pulse_voltage_v"],record["bias_pulse_positive_microamp"],record["bias_pulse_negative_microamp"],record["bias_pulse_relaxation_mv"],record["bias_pulse_energy_j"],record["bias_pulse_tick"]])
				entries_text.append("Interface polarization only; ionic mobility, electrodes, electrolyte identity, rechargeability and capacity remain UNKNOWN.")
			if record.has("temperature_rise_k"):
				entries_text.append("Thermal pulse: %.3f K -> %.3f K | rise %.3f K; melting point and phase transitions unknown." % [record["initial_temperature_k"],record["initial_temperature_k"]+record["temperature_rise_k"],record["temperature_rise_k"]])
			if record.has("phase_melted"):
				entries_text.append("Phase cycle: %s | peak %.2f K | %.1f J | cooled to baseline; recipe unknown." % ["melted and resolidified" if record["phase_melted"] else "no melting observed",record["phase_peak_k"],record["phase_input_j"]])
			if record.has("refined_lot"):
				entries_text.append("Refinement: %s | %.6f kg retained | %.2f%% -> %.2f%% target constituent | %.2f%% recovery" % [record["refined_lot"],record["refined_mass_kg"],100.0*record["feed_purity"],100.0*record["refined_purity"],100.0*record["target_recovery"]])
				entries_text.append("Rejected: %s | %.6f kg banked | %.1f J total; modeled anonymous constituents, not chemical identification." % [record["residue_lot"],record["residue_mass_kg"],record["refinement_energy_j"]])
			if record.has("refined_resistance_ohm"):
				entries_text.append("Refined contact test: %.3f ohm at 1 V | %s (scoped fixture)" % [record["refined_resistance_ohm"],record["electrical_kind"]])
			if record.has("electrical_lot"):
				entries_text.append("Formed electrical part: %s | %.6f kg" % [record["electrical_lot"],record["electrical_mass_kg"]])
			if record.has("electrical_qc_ohm"):
				entries_text.append("Electrical QC: %.3f ohm at 1 V | %s; no current or dielectric rating" % [record["electrical_qc_ohm"],"PASS" if record["electrical_qc_pass"] else "FAIL"])
			if record.has("tray_deflection_mm"):
				entries_text.append("Tray proof: %.3f mm at 20 N | %s (limit 0.75 mm)" % [record["tray_deflection_mm"],"PASS" if record["tray_proof_pass"] else "FAIL"])
			if record.has("tray_lot"):
				entries_text.append("Formed tray: %s | %.6f kg" % [record["tray_lot"],record["tray_mass_kg"]])
			if record.has("tray_length_mm"):
				entries_text.append("Tray dimensional QC: %.2f mm | %s (100 +/- 1 mm)" % [record["tray_length_mm"],"PASS" if record["tray_qc_pass"] else "FAIL"])
			if record.get("tray_installed",false):
				entries_text.append("Auxiliary tray installed | +0.5 kg storage capacity")
			if record.has("cast_lot"):
				entries_text.append("Manufactured output: %s | %.3f kg banked | %.1f J; purity unknown." % [record["cast_lot"],record["cast_mass_kg"],record["cast_energy_j"]])
			entries_text.append("Composition, hardness and untested thermal properties: unknown.")
	for o in host.sim.get_research_observations():
		if o["lot"] == research_lot:
			var force := (" | %.0f N" % o["force_n"]) if o.has("force_n") else ""
			entries_text.append("%s: %s%s | %.0f J | %.3f kg\n%s" % [o["test"],o["outcome"],force,o["energy_j"],o["mass_kg"],o["detail"]])
	research_journal.text = "\n\n".join(entries_text)
	refresh_specimen_summary()

# Read only: the physical lot and native receipts are the authority.
# Unknown properties are never inferred from its ID, mass or a visual proxy.
func refresh_specimen_summary() -> void:
	var record: Dictionary={}
	if host.sim.has_method("get_research_knowledge"):
		for row in host.sim.get_research_knowledge():
			if row.get("lot")==research_lot:
				record=row
				break
	var mass: float=host.sim.get_inventory_kg(research_lot)
	var lines: Array[String]=["SPECIMEN // "+research_lot,
		"Current original lot: %.3f kg | %s"%[mass,"present in inventory" if mass>0.0 else "no original mass remaining; historical evidence only"],
		"Origin: "+String(record.get("provenance","receipt unavailable"))]
	if record.has("source_body_id"):
		lines.append("Collected from "+String(record["source_body_id"]))
	lines.append("Appearance: "+String(record.get("optical_observation","UNKNOWN — perform optical investigation")))
	lines.append("Mechanical: "+("fractured at %.0f N"%record["fracture_at_n"] if record.has("fracture_at_n") else ("no fracture at %.0f N"%record["no_fracture_at_n"] if record.has("no_fracture_at_n") else "UNKNOWN")))
	lines.append("Electrical: "+("%.3f ohm (two-terminal)"%record["resistance_ohm"] if record.has("resistance_ohm") else "UNKNOWN"))
	lines.append("Thermal: "+("rise %.3f K (pulse)"%record["temperature_rise_k"] if record.has("temperature_rise_k") else "UNKNOWN"))
	lines.append("Phase behavior: "+("melted and resolidified" if record["phase_melted"] else "no melting observed under test") if record.has("phase_melted") else "Phase behavior: UNKNOWN")
	var metrology: String=ProcessObservation.metrology_text(record)
	lines.append(metrology if not metrology.is_empty() else "Volume and apparent density: UNKNOWN until measured")
	if record.has("fragment_screen_tick"):
		lines.append("Classified descendants: %.6f kg fine / %.6f kg coarse. See individual experimental receipts."%[record["fragment_fine_kg"],record["fragment_coarse_kg"]])
	var metals:=Identity.elements(record)
	lines.append("Metals found by X-ray: "+", ".join(metals) if not metals.is_empty() else "Composition and hardness: UNKNOWN")
	var counts: Dictionary={"ready":0,"blocked":0,"future instrument":0,"investigated":0}
	for q in research_rows:
		var state: String=q.get("state","")
		if counts.has(state):
			counts[state]+=1
	lines.append("Questions: %d ready | %d blocked | %d need instrument | %d investigated"%[counts["ready"],counts["blocked"],counts["future instrument"],counts["investigated"]])
	specimen_next_id=""
	for entry in entries:
		if entry.get("id")!="research:"+research_lot:
			continue
		for q in research_rows:
			if q.get("id")==entry.get("question_id") and q.get("state")!="investigated":
				specimen_next_id=q["id"]
				lines.append("NEXT: %s [%s]\n%s\n%s"%[q["question"],q["state"],entry.get("why",""),q["explanation"]])
				break
		break
	specimen_next.disabled=specimen_next_id.is_empty()
	if specimen_next_id.is_empty():
		lines.append("No prioritized question. Review the remaining question list.")
	specimen_summary.text=Plain.tidy("\n".join(lines))
	var view_receipt:=specimen_receipt(research_lot)
	specimen_view_button.disabled=view_receipt.is_empty()
	specimen_view_button.text=("Examine retained fractions and coupons" if view_receipt.has("fine_compact_tick") or view_receipt.has("coarse_compact_tick") else "Examine retained fractions") if view_receipt.has("fragment_screen_tick") else "Look at it closely"
	refresh_comparison(host.sim.get_research_knowledge() if host.sim.has_method("get_research_knowledge") else [])

# Comparison is evidence-only. No material identity or relative ranking is inferred.
func comparison_value(record: Dictionary, field: String, unit: String) -> String:
	var value: Variant=record.get(field)
	if not (value is int or value is float) or not is_finite(float(value)) or value<0.0:
		return "UNKNOWN"
	return "%.3f %s"%[value,unit]

func mechanical_evidence(record: Dictionary) -> String:
	if record.has("fracture_at_n"):
		return "fracture at "+comparison_value(record,"fracture_at_n","N")
	if record.has("no_fracture_at_n"):
		return "no fracture at "+comparison_value(record,"no_fracture_at_n","N")
	return "UNKNOWN"

func refresh_comparison(records: Array) -> void:
	hypothesis_plan={}
	hypothesis_summary.text=""
	var left: Dictionary={}
	var right: Dictionary={}
	var options: PackedStringArray=[]
	for record in records:
		if record.get("provenance")!="physical intake receipt":
			continue
		var lot: String=record.get("lot","")
		if lot.is_empty():
			continue
		if lot==research_lot:
			left=record
		elif not options.has(lot):
			options.append(lot)
			if lot==comparison_lot:
				right=record
	options.sort()
	if options!=comparison_options or comparison_picker.item_count==0:
		comparison_options=options
		comparison_picker.clear()
		comparison_picker.add_item("Choose a second specimen")
		for lot in options:
			comparison_picker.add_item(lot)
	if not options.has(comparison_lot) or left.is_empty():
		comparison_lot=""
		right={}
	comparison_picker.select(options.find(comparison_lot)+1)
	comparison_picker.disabled=left.is_empty() or options.is_empty()
	comparison_summary.text="Recover two independent physical specimens to compare earned evidence." if comparison_picker.disabled else "Choose a second specimen. Unknowns remain unknown."
	if right.is_empty():
		hypothesis_button.disabled=true
		return
	var lines: Array[String]=["A: "+research_lot+" | B: "+comparison_lot,
		"Original collected mass: "+comparison_value(left,"collected_mass_kg","kg")+" / "+comparison_value(right,"collected_mass_kg","kg"),
		"Remaining original mass: %.3f / %.3f kg (zero = historical evidence)"%[host.sim.get_inventory_kg(research_lot),host.sim.get_inventory_kg(comparison_lot)]]
	var a: float=ProcessObservation.optical_diameter(left)
	var b: float=ProcessObservation.optical_diameter(right)
	lines.append("Diameter proxy: "+("%.3f mm"%(a*1000.0) if a>0.0 else "UNKNOWN")+" / "+("%.3f mm"%(b*1000.0) if b>0.0 else "UNKNOWN"))
	lines.append("Two-terminal resistance: "+comparison_value(left,"resistance_ohm","ohm")+" / "+comparison_value(right,"resistance_ohm","ohm"))
	lines.append("Temperature rise (pulse): "+comparison_value(left,"temperature_rise_k","K")+" / "+comparison_value(right,"temperature_rise_k","K"))
	lines.append("Mechanical: "+mechanical_evidence(left)+" / "+mechanical_evidence(right))
	var ma: String=ProcessObservation.metrology_text(left)
	var mb: String=ProcessObservation.metrology_text(right)
	lines.append("Apparent density: "+(comparison_value(left,"density_proxy_kg_m3","kg/m3") if not ma.is_empty() else "UNKNOWN")+" / "+(comparison_value(right,"density_proxy_kg_m3","kg/m3") if not mb.is_empty() else "UNKNOWN"))
	lines.append("Phase behavior: "+("melted" if left["phase_melted"] else "no melting observed") if left.has("phase_melted") else "Phase behavior: UNKNOWN")
	lines[-1]+=" / "+(("melted" if right["phase_melted"] else "no melting observed") if right.has("phase_melted") else "UNKNOWN")
	if left.has("xrf_scan_tick") or right.has("xrf_scan_tick"):
		lines.append(XrfSpectrum.comparison_text(left,right))
	lines.append("Comparison does not establish composition, hardness or identical materials. Test conditions and geometry matter.")
	comparison_summary.text="\n".join(lines)
	refresh_hypothesis(left,right)

# Suggest an existing native question, never invent a measurement or authorize work.
func refresh_hypothesis(left: Dictionary,right: Dictionary) -> void:
	var a: String=left["lot"]
	var b: String=right["lot"]
	var da: float=ProcessObservation.optical_diameter(left)
	var db: float=ProcessObservation.optical_diameter(right)
	var notes: Array[String]=["HYPOTHESES // tentative, not material identification"]
	if da>0.0 and db>0.0 and is_equal_approx(da,db):
		notes.append("Matching diameter proxies do not establish equal composition or internal structure.")
	var same_load_difference: bool=false
	for pair in [[left,right],[right,left]]:
		var f: Variant=pair[0].get("fracture_at_n")
		var n: Variant=pair[1].get("no_fracture_at_n")
		if (f is float or f is int) and (n is float or n is int) and is_finite(float(f)) and is_finite(float(n)) and f>0 and n>=f:
			same_load_difference=true
	if same_load_difference:
		notes.append("Contrasting fracture evidence: one fractured at a load the other survived. Possible differences in defects, structure or composition; contact geometry remains a confounder.")
	# Prefer nondestructive missing paired observations; require remaining
	# physical material and native question readiness, never replay a receipt.
	for spec in [["optical_observation","inspect","Compare dimensions before attributing differences to material."],
		["resistance_ohm","electrical","Different electrical response could distinguish the specimens under controlled contacts."],
		["temperature_rise_k","thermal","Compare response to the modeled heat pulse; mass and geometry can affect it."],
		["volume_proxy_cm3","measure_density","Measure apparent density using the earned instrument; porosity and geometry may affect the result."]]:
		for pair in [[left,right],[right,left]]:
			var target: Dictionary=pair[0]
			var peer: Dictionary=pair[1]
			var lot: String=target["lot"]
			if target.has(spec[0]) or not peer.has(spec[0]) or host.sim.get_inventory_kg(lot)<=0.0:
				continue
			for q in host.sim.get_research_questions(lot):
				if q.get("id")==spec[1] and q.get("state") in ["ready","blocked","future instrument"]:
					hypothesis_plan={"lot":lot,"id":q["id"],"state":q["state"]}
					notes.append("Testable next question for "+lot+": "+String(q["question"])+" ["+String(q["state"])+"]")
					notes.append(String(spec[2])+" "+String(q["explanation"]))
					break
			if not hypothesis_plan.is_empty():
				break
		if not hypothesis_plan.is_empty():
			break
	if hypothesis_plan.is_empty():
		notes.append("No missing paired nondestructive test is currently offered for retained original material. Recover more specimens or develop instruments; historical evidence cannot be retested.")
	notes.append("No causal conclusion from these observations alone.")
	hypothesis_summary.text="\n".join(notes)
	hypothesis_button.disabled=hypothesis_plan.is_empty()

func select_hypothesis_experiment() -> void:
	if active_module!="Research" or not research_available() or hypothesis_plan.is_empty():
		return
	var wanted: Dictionary=hypothesis_plan.duplicate()
	refresh_comparison(host.sim.get_research_knowledge())
	if hypothesis_plan!=wanted:
		return
	# Navigation only. Native experiment action and gates remain separate.
	if not choose_lot(wanted["lot"]):
		return
	for j in range(research_rows.size()):
		if research_rows[j].get("id")==wanted["id"]:
			question_picker.select(j)
			question_picker.ensure_current_is_visible()
			pick_question(j)
			return

func pick_comparison(index: int) -> void:
	if active_module!="Research" or index<0 or index>comparison_options.size() or not research_available():
		return
	comparison_lot=comparison_options[index-1] if index>0 else ""
	refresh_comparison(host.sim.get_research_knowledge())

func specimen_receipt(lot: String) -> Dictionary:
	if lot.is_empty() or not research_available() or host.sim.is_research_bench() or not host.sim.has_method("get_research_knowledge"):
		return {}
	for row in host.sim.get_research_knowledge():
		if row.get("lot")!=lot or row.get("provenance")!="physical intake receipt":
			continue
		var receipt: Dictionary=row.duplicate(true)
		if row.has("fragment_screen_tick"):
			receipt["fine_remaining_kg"]=host.sim.get_inventory_kg("campaign-sieve-fine:"+lot)
			receipt["coarse_remaining_kg"]=host.sim.get_inventory_kg("campaign-sieve-coarse:"+lot)
			for fraction in ["fine","coarse"]:
				receipt[fraction+"_coupon_remaining_kg"]=host.sim.get_inventory_kg("campaign-coupon-"+fraction+":"+lot)
			return receipt if ProcessObservation.valid_fraction_receipt(receipt) else {}
		receipt["remaining_kg"]=host.sim.get_inventory_kg(lot)
		if receipt["remaining_kg"]>0 and ProcessObservation.optical_diameter(row)>0.0:
			return receipt
	return {}

func open_specimen_view() -> void:
	if active_module!="Research" or specimen_receipt(research_lot).is_empty():
		return
	observed_specimen_lot=research_lot
	show_module("Observe")

func select_specimen_next() -> void:
	if active_module!="Research" or not research_available() or specimen_next_id.is_empty():
		return
	# Select only. Execution still requires an explicit player action and native gate.
	var wanted:=specimen_next_id
	refresh_research()
	for i in range(research_rows.size()):
		if research_rows[i].get("id")==wanted and specimen_next_id==wanted:
			question_picker.select(i)
			question_picker.ensure_current_is_visible()
			pick_question(i)
			return

# Coloured dots in the specimen list: blue is loaded, green can be loaded, grey
# cannot. The words are in the row below and in each entry's tooltip.
static var load_dots: Dictionary = {}
static func load_dot(color: Color) -> Texture2D:
	if not load_dots.has(color):
		var image := Image.create_empty(12, 12, false, Image.FORMAT_RGBA8)
		for x in 12:
			for y in 12:
				var edge := clampf(5.5 - Vector2(x - 5.5, y - 5.5).length(), 0.0, 1.0)
				image.set_pixel(x, y, Color(color, edge))
		load_dots[color] = ImageTexture.create_from_image(image)
	return load_dots[color]

func loading_available() -> bool:
	return host.integrated_awakening and research_available() and not host.sim.is_research_bench() and host.sim.has_method("get_specimen_load_blocker")

## The sample NEXT asks for, and what NEXT says to do.
var needed_lot := ""
var needed_step := ""

## What became of a sample that can never go in the fixture again, or "".
func sample_spent(lot: String) -> String:
	if lot==host.sim.get_campaign_crusher_lot():
		return ""
	var why: String=host.sim.get_specimen_load_blocker(lot)
	# "The arm is ...", "The fixture is ...": busy now, not spent for good.
	if why.is_empty() or why.begins_with("The "):
		return ""
	return "crushed" if why.begins_with("It was crushed") else "used up"

## One row for each rock, however many pieces of it were picked up. The rock the goal
## needs comes first, then those with a piece that can still be tested, then what is
## spent. An open list is left alone. A row stands for the piece shown below it.
func list_samples(samples: PackedStringArray) -> void:
	var loading:=loading_available()
	var rocks:={}
	var gone:={}
	for lot in samples:
		rocks.get_or_add(Identity.rock_of(lot),[]).append(lot)
		gone[lot]=sample_spent(lot) if loading else ""
	var first:=[]
	var usable:=[]
	var spent:=[]
	for rock in rocks:
		var lots: Array=rocks[rock]
		var left: Array=lots.filter(func(lot): return gone[lot].is_empty())
		var stands: String=piece_for(lots,left)
		var text:=rock_words(rock,lots)
		if loading and lots.has(needed_lot):
			first.append([stands,"NEEDED NOW: "+text])
		elif left.is_empty():
			spent.append([stands,"%s, %s"%[text,"processed, material left" if lots.any(holds_material) else gone[stands]]])
		else:
			usable.append([stands,text if lots.size()==1 else "%s, %d piece%s left"%[text,left.size(),"" if left.size()==1 else "s"]])
	row_pieces.clear()
	for lots in rocks.values():
		for lot in lots:
			row_pieces[lot]=lots
	var order:=PackedStringArray()
	var words:=PackedStringArray()
	for row in first+usable+spent:
		order.append(row[0])
		words.append(row[1])
	list_pieces(rocks.get(Identity.rock_of(research_lot),[]),gone)
	refresh_sample_need(samples)
	var same: bool=sample_lots==order and sample_words==words and sample_picker.item_count==order.size()
	if same or (sample_picker.get_popup().visible and sample_picker.item_count==order.size()):
		return
	sample_lots=order
	sample_words=words
	sample_picker.clear()
	for word in words:
		sample_picker.add_item(word)

## A rock with one piece is called by that piece, one with more by the rock.
func rock_words(rock: String,lots: Array) -> String:
	if lots.size()==1:
		return Plain.lot(lots[0])
	return Plain.lot(rock) if rock.begins_with("awakening-lot-") else Plain.lot(lots[0]).get_slice(", ",0)

## The piece a rock's row opens: the chosen one, the needed one, or the one with the
## most tests done, so that nothing is tested twice without a reason.
func piece_for(lots: Array,left: Array) -> String:
	for wanted in [research_lot,needed_lot]:
		if lots.has(wanted):
			return wanted
	var best: String=lots[-1] if left.is_empty() else left[0]
	var most:=-1
	for lot in left:
		var done:=tests_done(lot)
		if done>most:
			most=done
			best=lot
	return best

func list_pieces(lots: Array,gone: Dictionary) -> void:
	var shown:=PackedStringArray()
	var words:=PackedStringArray()
	for lot in lots:
		var made: bool=not String(gone[lot]).is_empty()
		# Used up and nothing made from it is left: only its reports remain, in Materials.
		if made and lot!=research_lot and not holds_material(lot):
			continue
		shown.append(lot)
		words.append(piece_words(lot,String(gone[lot])))
	piece_row.visible=lots.size()>1
	piece_note.text="" if shown.size()==lots.size() else "%d used up"%(lots.size()-shown.size())
	if piece_picker.get_popup().visible and piece_picker.item_count==shown.size():
		return
	if shown!=piece_lots or piece_picker.item_count!=shown.size():
		piece_lots=shown
		piece_picker.clear()
		for word in words:
			piece_picker.add_item(word)
	for i in words.size():
		if piece_picker.get_item_text(i)!=words[i]:
			piece_picker.set_item_text(i,words[i])
	var at:=shown.find(research_lot)
	if piece_picker.selected!=at:
		piece_picker.select(at)

func piece_words(lot: String,gone: String) -> String:
	var name_text:=Plain.lot(lot)
	var text:="First piece" if lot==Identity.rock_of(lot) else name_text.get_slice(", ",name_text.get_slice_count(", ")-1).capitalize()
	if not gone.is_empty():
		return "%s: %s"%[text,"processed, material left" if holds_material(lot) else gone]
	if lot==needed_lot:
		text="NEEDED NOW: "+text
	var done:=tests_done(lot)
	return "%s: %s"%[text,"not tested yet" if done==0 else "%d test%s done"%[done,"" if done==1 else "s"]]

func tests_done(lot: String) -> int:
	for r in latest_snapshot.get("campaign_research",[]):
		if r["lot"]==lot:
			return r["questions"].filter(func(q): return q["state"]=="investigated").size()
	return 0

func holds_material(lot: String) -> bool:
	return latest_snapshot.get("campaign_research",[]).any(func(r): return r.get("lot")==lot and MaterialCatalog.has_stock(r))

## Any sample by its stored name, whichever row or piece it is shown as.
func choose_lot(lot: String) -> bool:
	if not research_available() or not host.sim.get_research_samples().has(lot):
		return false
	load_message=""
	research_lot=lot
	research_id=""
	research_message=""
	refresh_research()
	return true

func refresh_sample_need(samples: PackedStringArray) -> void:
	sample_need.hide()
	if chosen_id.is_empty() or not loading_available() or needed_lot==research_lot:
		return
	if samples.has(needed_lot):
		if Identity.rock_of(needed_lot)==Identity.rock_of(research_lot):
			sample_need.text="Your goal needs another piece of this rock: %s. Choose it under Piece."%Plain.lot(needed_lot)
		else:
			sample_need.text="Your goal needs %s. It is first in the list."%Plain.lot(needed_lot)
	elif needed_step.begins_with("Recovery"):
		sample_need.text="None of these samples is the next step for your goal. Do this first: "+Plain.tidy(needed_step)
	else:
		return
	sample_need.add_theme_color_override("font_color",Look.AMBER)
	sample_need.show()

func refresh_loading(samples: PackedStringArray) -> void:
	load_row.visible = loading_available()
	load_note.visible = false
	if not load_row.visible:
		return
	var seated: String = host.sim.get_campaign_crusher_lot()
	if not pending_load.is_empty() and not arm_folded():
		var arm: Dictionary = host.sim.get_arm_state(0)
		if arm.get("deployed", false) and not arm.get("deploying", false):
			var wanted := pending_load
			pending_load = ""
			load_message = finish_loading(wanted)
			seated = host.sim.get_campaign_crusher_lot()
	var busy: bool = not host.sim.get_phase_cycle().is_empty()
	for i in samples.size():
		var pieces: Array = row_pieces.get(samples[i], [samples[i]])
		var why: String = "" if samples[i] == seated else host.sim.get_specimen_load_blocker(samples[i])
		# The row stands for the whole rock: another piece of it may still go in.
		if not why.is_empty() and pieces.any(func(lot): return lot != samples[i] and host.sim.get_specimen_load_blocker(lot).is_empty()):
			why = ""
		sample_picker.set_item_icon(i, load_dot(Look.ICE if samples[i] == seated else Look.GREEN if why.is_empty() else Look.MUTED))
		sample_picker.set_item_tooltip(i, "In the fixture now" if samples[i] == seated else "Can be loaded" if why.is_empty() else why)
	load_status.text = "In the fixture: %s" % ("nothing" if seated.is_empty() else Plain.lot(seated) + (" (working)" if busy else ""))
	load_status.add_theme_color_override("font_color", Look.ICE if not seated.is_empty() else Look.MUTED)
	var refusal := load_refusal(research_lot)
	load_button.text = "Loaded" if seated == research_lot and not seated.is_empty() else "Swap for this specimen" if not seated.is_empty() else "Load this specimen"
	load_button.disabled = not refusal.is_empty() or seated == research_lot or not pending_load.is_empty()
	load_button.tooltip_text = refusal
	unload_button.text = "Abort" if busy else "Unload"
	unload_button.disabled = seated.is_empty()
	load_note.text = ("Cannot load %s: %s." % [Plain.lot(research_lot), Plain.tidy(refusal)]) if not refusal.is_empty() and seated != research_lot else load_message
	load_note.add_theme_color_override("font_color", Look.AMBER if not refusal.is_empty() else Look.MUTED)
	load_note.visible = not load_note.text.is_empty()

## Why the chosen specimen cannot go in, or "" when one press gets it there.
func load_refusal(lot: String) -> String:
	var why: String = host.sim.get_specimen_load_blocker(lot)
	if not why.is_empty():
		return why
	if recovery == null or not recovery.optical_online():
		return "The optical feed is off. Switch Optics and CPU on"
	if recovery.state not in ["idle", "complete"]:
		return "The arm is busy. Finish that in Recovery"
	if arm_folded() and host.survival_energy().get("off_spine", false):
		if recovery.departure_info().get("in_orbit", false):
			return "This fixture needs the surface arm. Open Fleet for orbital work"
		return "The arm cannot unfold down here. Drive back up to the crash site first"
	return ""

## One press does the whole setup: unload an idle fixture, unfold the arm,
## change its tool, then stage the specimen for the eye or seat it.
func load_specimen() -> void:
	if active_module != "Research" or not loading_available() or load_button.disabled:
		return
	load_message = ""
	if not host.sim.get_campaign_crusher_lot().is_empty():
		host.sim.release_campaign_crusher()
	if arm_folded():
		if host.sim.toggle_arm(0):
			pending_load = research_lot
			load_message = "Unfolding the arm, then it loads %s." % Plain.lot(research_lot)
		else:
			load_message = "The arm cannot unfold here. Stop on level ground first."
	else:
		load_message = finish_loading(research_lot)
	refresh()

func finish_loading(lot: String) -> String:
	if not load_refusal(lot).is_empty():
		return "Not loaded: %s." % load_refusal(lot)
	var inspected: bool = host.sim.get_research_questions(lot).any(func(q): return q["id"] == "inspect" and q["state"] == "investigated")
	if bool(host.sim.get_arm_state(0).get("tool_attached", false)) != inspected and recovery.tool_change_allowed():
		recovery.fit_tool()
	if not inspected:
		return "%s is in front of the eye. Inspect it first; the other tests come after that." % Plain.lot(lot) if host.sim.stage_campaign_optics(lot) else "Not loaded: the arm could not clear the view."
	return "%s is in the fixture." % Plain.lot(lot) if host.sim.seat_campaign_crusher(lot) else "Not loaded: the arm or its tool is not ready."

func pick_sample(index: int) -> void:
	if index < 0 or index >= sample_picker.item_count:
		return
	choose_lot(sample_lots[index])

func present_xrf_report(record: Dictionary) -> void:
	var report: String=XrfSpectrum.report_text(record)
	var lot: String=String(record.get("lot","")) if not report.is_empty() else ""
	if lot!=xrf_report_lot or report.is_empty():
		xrf_report_button.set_pressed_no_signal(false)
	xrf_report_lot=lot
	xrf_report.text=report
	xrf_report_button.visible=not report.is_empty()
	xrf_report.visible=xrf_report_button.visible and xrf_report_button.button_pressed

## The active project's plan as jobs for the sample changer, kept up to date while it has that order.
func order_lab() -> void:
	if not host.ready_for_boot or not host.sim.has_method("set_lab_needs"):
		return
	var info: Dictionary=host.sim.get_laboratory()
	if not info.get("project",false):
		return
	var needs:=lab_needs()
	if needs["jobs"]!=info["jobs"] or PackedStringArray(needs["spare"])!=info["spare"]:
		host.sim.set_lab_needs(needs["jobs"],PackedStringArray(needs["spare"]))

func lab_needs() -> Dictionary:
	# Only whole samples that the player has left in the program.
	var open: Array=host.sim.get_laboratory()["samples"].filter(func(x): return not x["kept"]).map(func(x): return x["lot"])
	for item in entries:
		if item["id"]==chosen_id:
			var needs:=Plan.lab_needs(item,latest_snapshot)
			needs["jobs"]=needs["jobs"].filter(func(job): return job["lot"] in open)
			needs["title"]=String(item["title"])
			needs["next"]=String(Plan.for_item(item,latest_snapshot)["next"].get("title",""))
			return needs
	return {"jobs":[],"spare":[],"title":"","next":""}

## The laboratory answers questions while the player looks elsewhere. What it answered is not news
## about something still to do, so it leaves the count on the Research tab.
func drop_answered_questions() -> void:
	if not host.sim.has_method("get_laboratory"):
		return
	var reports:=int(host.sim.get_laboratory().get("reports",0))
	if reports==lab_reports_seen:
		return
	lab_reports_seen=reports
	var answered: Dictionary={}
	for key in newly_ready_questions.keys():
		var at: int=String(key).rfind(":")
		var lot:=String(key).left(at)
		if not answered.has(lot):
			answered[lot]=host.sim.get_research_questions(lot).filter(func(q): return q["state"]=="investigated").map(func(q): return String(q["id"]))
		if String(key).substr(at+1) in answered[lot]:
			newly_ready_questions.erase(key)
			unlock_causes.erase(key)

## New questions that the main path or the player's own goal asks next. Every other
## one is optional: counting them all said "246 new" and sounded like a duty.
func wanted_unlocks() -> int:
	if not host.integrated_awakening:
		return newly_ready_questions.size()
	var wanted:={}
	for item in entries if not newly_ready_questions.is_empty() else []:
		if Planner.optional(item["id"]) and item["id"]!=chosen_id:
			continue
		var next: Dictionary=Plan.for_item(item,latest_snapshot)["next"]
		var key:=String(next.get("lot",""))+":"+String(next.get("question_id",""))
		if newly_ready_questions.has(key):
			wanted[key]=true
	return wanted.size()

## D03: list this lot's unacknowledged unlocks and mark the Research tab.
func refresh_unlock_notice() -> void:
	drop_answered_questions()
	var unlocked: Array=[]
	for q in research_rows:
		var key: String=research_lot+":"+String(q["id"])
		if newly_ready_questions.has(key):
			unlocked.append({"question":String(q["question"]),"cause":String(unlock_causes.get(key,"")),"seq":int(newly_ready_questions[key])})
	# Newest unlocks first.
	unlocked.sort_custom(func(a,b): return a["seq"]>b["seq"])
	research_unlock.text=Unlock.summary(research_lot,unlocked)
	research_unlock.visible=not unlocked.is_empty()
	research_unlock_go.visible=research_unlock.visible
	for button in module_tabs.get_children():
		if String(button.get_meta("module",""))=="Research":
			button.text=Unlock.tab_label("Research",wanted_unlocks())

## Navigation only: select the first newly unlocked step; never runs it.
func show_first_unlock() -> void:
	for i in research_rows.size():
		if newly_ready_questions.has(research_lot+":"+String(research_rows[i]["id"])):
			question_picker.select(i)
			acknowledge_question(i)
			question_picker.grab_focus()
			return

func acknowledge_question(index: int) -> void:
	if index<0 or index>=research_rows.size():
		return
	newly_ready_questions.erase(research_lot+":"+String(research_rows[index]["id"]))
	pick_question(index)
	refresh_research()

func pick_question(index: int) -> void:
	if index < 0 or index >= research_rows.size():
		return
	var q: Dictionary = research_rows[index]
	if research_id != q["id"]:
		research_message=""
	research_id = q["id"]
	method_reference.text=Methods.describe(research_id)
	method_reference.visible=not method_reference.text.is_empty()
	var spectrum_record: Dictionary={}
	if research_id in ["scan_xrf","calibrate_xrf"] and host.sim.has_method("get_research_knowledge"):
		for record in host.sim.get_research_knowledge():
			if record.get("lot")==research_lot:
				spectrum_record=record
				break
	xrf_spectrum.present(spectrum_record if research_id=="scan_xrf" else {})
	present_xrf_report(spectrum_record if research_id=="scan_xrf" else {})
	if research_id=="scan_xrf" and xrf_spectrum.visible:
		var inventory_lot: String=("campaign-fragments:" if spectrum_record["xrf_scan_scope"]=="fragments" else "")+research_lot
		var scope: String=XrfSpectrum.scope_summary(spectrum_record,host.sim.get_inventory_kg(inventory_lot))
		if not scope.is_empty():
			method_reference.text+="\n\n"+scope
	if research_id=="calibrate_xrf":
		var reference: String=XrfSpectrum.reference_summary(spectrum_record)
		if not reference.is_empty():
			method_reference.text+="\n\n"+reference
	var state: String = q["state"]
	# Keep a receipt-confirmed result for this selection; discard setup/start
	# text once native evidence has arrived. Selection changes clear all feedback.
	if state=="investigated" and not research_message.begins_with("Recorded:"):
		research_message=""
	var feedback: String = research_message
	research_info.add_theme_color_override("font_color",Planner.status_color(state))
	research_info.text = ("DEVELOPER RESEARCH BENCH — synthetic samples, placement and load; not campaign acquisition.\n\n" if host.sim.is_research_bench() else "") + "%s\n%s\n%s\n%s" % [q["question"],state,q["explanation"],feedback]
	if Planner.PURPOSES.has(research_id):
		research_info.text+="\nPurpose: "+Planner.PURPOSES[research_id]

	var budget: String=XrfSpectrum.energy_preview(research_id,String(q["state"]),host.sim.get_stored_energy_j())
	if not budget.is_empty():
		research_info.text+="\n"+budget
	if research_work_label.visible:
		var power: Dictionary=latest_snapshot["survival_energy"]
		var active: bool=host.sim.has_method("get_phase_cycle") and not host.sim.get_phase_cycle().is_empty()
		research_work_label.text=ResearchEnergy.describe(power,q,active)
	var setup := research_setup_step({"state":state,"reason":q["explanation"],"lot":research_lot,"question_id":research_id})
	research_run.disabled = state != "ready" and not setup in QUICK_SETUP
	research_run.text = SET_UP if setup in QUICK_SETUP else Consumption.run_label(research_id) if state != "investigated" else "Run selected experiment"
	research_consumption.visible = false
	if state != "investigated" and Consumption.consumes(research_id):
		var active_title := ""
		for item in entries:
			if item["id"] == chosen_id:
				active_title = String(item["title"])
		research_consumption.text = Consumption.warning(research_id, research_lot, chosen_id, active_title, last_untreated(research_lot))
		research_consumption.visible = true
	show_readiness(q)
	refresh_press(q)

func last_untreated(lot: String) -> bool:
	if not host.sim.has_method("get_cell_role_status"):
		return false
	var fresh: Array=Array(host.sim.get_research_samples()).filter(func(id):
		var role: Dictionary=host.sim.get_cell_role_status(id)
		return role["ready"] or not String(role["test"]).is_empty())
	return fresh.size()==1 and fresh[0]==lot

func readiness_context() -> Dictionary:
	var ctx := {"lot":research_lot}
	if not research_available() or not host.sim.has_method("get_power_allocations"):
		return ctx
	var allocation: PackedFloat64Array=host.sim.get_power_allocations()
	if allocation.size() > 3:
		ctx["optics_on"]=allocation[0]>0.0
		ctx["cpu_on"]=allocation[2]>0.0
		ctx["thermal_on"]=allocation[3]>0.0
	var power: Dictionary=latest_snapshot.get("survival_energy",{})
	ctx["reserve_j"]=float(power.get("reserve_j",host.sim.get_stored_energy_j()))
	ctx["depleted"]=bool(power.get("depleted",false))
	ctx["inventory_kg"]=host.sim.get_inventory_kg(research_lot)
	ctx["tool_fitted"]=bool(host.sim.get_arm_state(0).get("tool_attached",false))
	if host.sim.has_method("get_campaign_crusher_lot"):
		ctx["fixture_lot"]=host.sim.get_campaign_crusher_lot()
		ctx["fixture_load_n"]=host.sim.get_campaign_crusher_load_n()
	return ctx

func show_readiness(q: Dictionary) -> void:
	for child in readiness_box.get_children():
		readiness_box.remove_child(child)
		child.queue_free()
	readiness_rows = []
	if not host.integrated_awakening or host.sim.is_research_bench():
		return
	readiness_rows = Readiness.checks(q, readiness_context())
	if readiness_rows.is_empty():
		return
	var head := Label.new()
	head.text = Readiness.summary(readiness_rows)
	readiness_box.add_child(head)
	for r in readiness_rows:
		var line := Button.new()
		line.flat = true
		line.alignment = HORIZONTAL_ALIGNMENT_LEFT
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		line.text = Readiness.row_text(r)
		line.add_theme_color_override("font_color", Readiness.color(r))
		line.disabled = String(r["fix"]).is_empty()
		line.tooltip_text = "Show the control that fixes this." if not line.disabled else ""
		line.pressed.connect(focus_readiness_fix.bind(String(r["fix"])))
		readiness_box.add_child(line)

## Navigation only: focus the existing control. Nothing is switched or run.
func focus_readiness_fix(fix: String) -> Control:
	var target: Control = null
	match fix:
		"cpu": target = research_circuit_buttons.get(2)
		"optics": target = research_circuit_buttons.get(0)
		"thermal": target = research_circuit_buttons.get(3)
		"tool": target = research_tool_button
		"stage": target = research_stage
		"seat": target = crusher_seat
		"release": target = crusher_release
		"load": target = crusher_low
		"recharge", "recovery":
			show_module("Recovery" if recovery != null else "Power")
			return null
	if target != null and target.is_visible_in_tree():
		target.grab_focus()
	return target

func crusher_command(action: String) -> void:
	if active_module != "Research" or not research_available() or not host.sim.has_method("seat_campaign_crusher"):
		return
	var ok := false
	match action:
		"seat": ok = host.sim.seat_campaign_crusher(research_lot)
		"low": ok = host.sim.get_campaign_crusher_lot() == research_lot and host.sim.set_campaign_crusher_load(1)
		"high": ok = host.sim.get_campaign_crusher_lot() == research_lot and host.sim.set_campaign_crusher_load(2)
		"top": ok = host.sim.get_campaign_crusher_lot() == research_lot and host.sim.set_campaign_crusher_load(3)
		"release": ok = host.sim.release_campaign_crusher()
	var done: String = {"seat":"%s is in the fixture."%research_lot,"low":"Pressing with 250 N.","high":"Pressing with 750 N.","top":"Pressing with 1500 N.","release":"The fixture is empty."}[action]
	research_message = done if ok else "The fixture refused that. "+load_refusal(research_lot)
	refresh()

func stage_research() -> void:
	if active_module != "Research" or research_stage.disabled:
		return
	research_message = "Specimen logically staged at intake; power optics to inspect." if host.sim.stage_campaign_optics(research_lot) else "Staging refused."
	refresh()

func run_research() -> void:
	if active_module != "Research" or not research_available() or research_run.disabled:
		return
	if research_run.text==SET_UP:
		set_up_experiment()
		return
	var result: Dictionary = host.sim.run_research_question(research_lot,research_id)
	if result["accepted"]:
		var feedback: String=XrfSpectrum.receipt_feedback(research_id,research_lot,host.sim.get_research_knowledge() if host.sim.has_method("get_research_knowledge") else [])
		research_message = feedback if not feedback.is_empty() else "Recorded: " + String(result["observation"]["detail"]) if result.has("observation") else "Process started. Native work continues in simulation; results bank after completion."
	else:
		research_message = "Refused: " + String(result["refusal"])
	refresh()

func module_text(module: String, s: Dictionary) -> String:
	var integrity: Dictionary = s.get("integrity", {})
	match module:
		"Power":
			var lines: Array[String] = ["POWER DISTRIBUTION", "",
				"Stored battery energy: " + number_text(s.get("energy_j"), 0.001, "kJ")]
			var allocations: Variant = s.get("allocations")
			if allocations is PackedFloat64Array and allocations.size() == 4:
				for i in range(4):
					lines.append(["Sensors", "Propulsion circuit", "CPU", "Thermal"][i] + ": " + number_text(allocations[i], 1.0, "W"))
			else:
				lines.append("Circuit allocations: unknown")
			var p: Dictionary = s.get("survival_energy",{})
			if p.is_empty():
				lines.append_array(["", "Battery capacity: unverified", "Surviving solar fragment output: unverified", "Legacy simulation baseline; not a calibrated wreck energy model."])
			else:
				lines.append_array(["","Reserve: %.1f%% of %.2f kJ" % [100.0*p["charge_fraction"],p["capacity_j"]/1000.0],"Total solar generation: %.2f W (collector %.2f W)" % [p["generation_w"],p.get("collector_generation_w",0.0)],"Effective incident light: %.1f W/m²" % p["irradiance_w_m2"],"Allocated load: %.2f W | net %+.2f W" % [p["load_w"],p["net_w"]],"Reserve CRITICAL: reduce load or hibernate." if p["critical"] else "Reserve above critical threshold.","Passive recharge; CPU must be explicitly restarted." if p["hibernate"] else "Powered circuits active."])
				if p.has("seconds_at_current_load"):
					lines.append("Conditional endurance: %.1f s at current light/load (excludes experiment and repair work)." % p["seconds_at_current_load"])
				else:
					lines.append("No deficit at this instant; illumination changes over time.")
				lines.append("Provisional opening light cycle, not an identified world or measured orbital period.")
				lines.append("Ground drive: %.0f N proxy | %s" % [p.get("drive_force_n",0.0),"TRIAL ACTIVE" if p.get("ground_trial_active",false) else String(p.get("ground_trial_blocker","unavailable")) if not String(p.get("ground_trial_blocker","unavailable")).is_empty() else "ready for bounded trial"])
				if float(p.get("drive_force_n",0.0))>0.0:
					lines.append("Heading: %s" % heading_text(float(p.get("heading_degrees",0.0))))
					if not String(p.get("ground_result","")).is_empty():
						lines.append(String(p["ground_result"]))
				lines.append("Local ground traction only. Buttons: 400 J per pulse, drive up to 4 s or turn on the spot up to 15°. In the optical view, hold W/S to drive and A/D to turn; energy is used as you move. The ramp to the basin floor starts at the crash point: face 90° right and drive.")
			return "\n".join(lines)
		"Materials":
			return "MATERIAL STORAGE\n\nStored mass: %s\nStorage capacity: %s\n\nComposition and fabrication capability beyond the catalog below remain unverified. Stored mass alone is not a construction-ready inventory.\n\n%s" % [
				number_text(s.get("stored_kg"), 1.0, "kg"), number_text(s.get("storage_capacity_kg"), 1.0, "kg"), MaterialCatalog.catalog_text(s.get("campaign_research",[]),material_filter_key,s.get("bulk_rock",[]),String(s.get("drill_bit","")))]
		"Diagnostics":
			return "SYSTEM DIAGNOSTICS\n\nCPU integrity: %s\nSensor integrity: %s\nThermal integrity: %s\nOptical feed: %s\nPropulsion hardware: absent in opening wreck\n\nLegacy native drive integrity is not evidence of installed hardware. No thrust commands exposed in this scene." % [
				number_text(integrity.get("computation"), 100.0, "%"), number_text(integrity.get("sensors"), 100.0, "%"),
				number_text(integrity.get("thermal"), 100.0, "%"), "active" if s.get("eye_online", false) else "offline"]
		"Knowledge":
			return "KNOWLEDGE / OBSERVATION\n\nLocation: unidentified\nVisual observation: %s\nEnvironmental composition: unknown\nAtmosphere: unknown\nResource deposits: unverified\n\nAn optical feed is not chemical analysis or a mapped world. Recorded specimen evidence is available in Research; engineering recommendations use campaign receipts only." % [
				"live feed available" if s.get("eye_online", false) else "not currently available"] + "\n\n" + XrfSpectrum.catalog_text(s.get("campaign_research",[])) + "\n\n" + Methods.reference_text()
	return ""

func inspect_id(id: String) -> void:
	for i in entries.size():
		if entries[i]["id"]==id:
			inspect_index(i)

func inspect_index(index: int) -> void:
	if index < 0 or index >= entries.size():
		return
	var item := entries[index]
	inspected_id = item["id"]
	projects.mark(inspected_id)
	project_head.text = String(item["title"])
	for child in project_badge.get_children():
		project_badge.remove_child(child)
		child.queue_free()
	for row in projects.rows:
		if row["id"]==inspected_id:
			project_badge.add_child(ProjectBrowser.badge(row["status"]))
			var meaning:=Label.new()
			meaning.theme_type_variation="MutedLabel"
			meaning.text=String(ProjectBrowser.STATUSES[row["status"]]["means"])+(" This is your active project." if inspected_id==chosen_id else "")
			project_badge.add_child(meaning)
	select_button.disabled = inspected_id==chosen_id
	detail.text = "%s\n\n%s\n\nREASON\n%s\n\nPREREQUISITES\n%s\n\nSelection records intent only. No materials consumed and no hardware granted." % [item["title"],item["state"],item["why"],item["requirements"]]
	var method_text: String=Methods.describe(String(item.get("question_id","")))
	if not method_text.is_empty():
		detail.text+="\n\n"+method_text
	power_button.visible = inspected_id == "optics"
	power_button.disabled = item["state"] != "POWER TEST AVAILABLE"
	var dependency: Dictionary = item.get("dependencies",{})
	if not dependency.is_empty():
		if not dependency.get("valid",false):
			detail.text += "\n\nDEPENDENCY GRAPH INVALID — planning blocked."
	var prototype: Dictionary=item.get("prototype",{})
	if not prototype.is_empty():
		# The full ordered route is in the plan above; keep only lots that cannot advance it.
		for exclusion in prototype.get("excluded",[]):
			detail.text+="\nUnavailable for this route: "+String(exclusion)
	research_link.visible = not Planner.project_target(item).is_empty()
	show_plan(item)

func show_plan(item: Dictionary) -> void:
	current_plan = Plan.for_item(item, latest_snapshot)
	plan_stages = PlanStages.of(current_plan, item)
	for child in plan_box.get_children():
		plan_box.remove_child(child)
		child.queue_free()
	plan_line("WHY THIS PROJECT: " + PurposeGuide.need(item), Look.ICE)
	if Planner.optional(String(item["id"])):
		plan_line("OPTIONAL RESEARCH: nothing you need to launch waits for this.", Look.ICE)
	for need in PartNeeds.of(plan_stages, latest_snapshot.get("campaign_research", [])):
		plan_line("IT NEEDS: " + need["need"] + ".", Look.AMBER)
		plan_line("     " + need["answer"], Look.ICE if need["found"] else Look.MUTED)
	plan_line(PlanStages.header(plan_stages)).theme_type_variation = "HeadingLabel"
	for i in plan_stages.size():
		var one: Dictionary = plan_stages[i]
		plan_line("%d. [%s] %s" % [i + 1, Plan.label(one["state"]), one["title"]], Plan.color(one["state"]))
		if one["state"] == Plan.DONE:
			continue
		plan_line("     WHERE: " + String(one["where"]), Look.ICE if not one["next"].is_empty() else Look.MUTED)
		plan_line("     WHY: " + String(one["why"]), Look.MUTED)
		if not String(one["now"]).is_empty():
			plan_line("     %s: %s" % ["NOW" if not one["next"].is_empty() else "WHAT", String(one["now"]).replace("\n", "\n     ")], Look.MUTED)
	var at := PlanStages.current(plan_stages)
	var next: Dictionary = current_plan["next"]
	plan_go.visible = at >= 0 and (next.has("question_id") or next.has("module") or next.has("project"))
	if plan_go.visible:
		plan_go.text = "Go to step %d: %s" % [at + 1, plan_stages[at]["title"]]

func plan_line(text: String, color := Color.WHITE) -> Label:
	var line := PlanLine.new(Plain.tidy(text), color)
	if color != Color.WHITE:
		line.add_theme_color_override("font_color", color)
	plan_box.add_child(line)
	return line

## Navigation only: opens the screen for the next step. Never runs it.
func go_to_plan_step() -> void:
	var next: Dictionary = current_plan.get("next", {})
	if next.has("cell_action") and cell_lab != null:
		open_cell_step(next)
		return
	if next.has("question_id") and focus_research_target(next):
		return
	if next.has("module"):
		show_module(String(next["module"]))
	elif next.has("project"):
		# Another Engineering project, e.g. optics recovery for the arm plan.
		show_module("Engineering")
		for i in entries.size():
			if entries[i]["id"] == next["project"]:
				inspect_index(i)
				return

func open_cell_step(next: Dictionary) -> void:
	show_module("Research")
	cell_lab_toggle.button_pressed = true
	cell_lab.focus_plan_action(String(next.get("cell_lot", "")), String(next["cell_action"]))
	reveal(get_viewport().gui_get_focus_owner() if get_viewport().gui_get_focus_owner() != null else cell_lab)

func open_related_research() -> void:
	refresh()
	for item in entries:
		if item["id"]==inspected_id:
			focus_research_target(Planner.project_target(item))
			return

func select_inspected() -> void:
	if not inspected_id.is_empty():
		chosen_id = inspected_id
		goal_closed=""
	refresh()

func update_active() -> void:
	selected_label.text = "ACTIVE PROJECT: none selected" if chosen_id.is_empty() else "ACTIVE PROJECT: review Engineering"
	selected_label.modulate.a = 0.0 if chosen_id.is_empty() else 1.0   # nothing chosen needs no words
	for item in entries:
		if item["id"] == chosen_id:
			selected_label.text = "ACTIVE PROJECT: %s // %s" % [item["title"],item["state"]]
			var next: Dictionary = Plan.for_item(item, latest_snapshot)["next"]
			if not next.is_empty():
				selected_label.text += " // next: " + String(next["title"])
			break
	selected_label.text = Plain.tidy(selected_label.text)

func run_optical_test() -> void:
	if inspected_id != "optics" or power_button.disabled:
		return
	host.route_optical_power(true)
	refresh()
