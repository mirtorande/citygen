extends Node3D
## Standalone city generator viewer: parameters (left), timeline (bottom),
## event log / building history / wiki (right), 3D view in the middle.

const MODES := ["Materials", "Construction era", "Era of current state"]
const UI_SCALES: Array[float] = [0.75, 0.85, 1.0, 1.15, 1.3, 1.5, 1.75, 2.0]
const SETTINGS_PATH := "user://settings.cfg"

var model: CityModel
var renderer := CityRenderer.new()
var camera := OrbitCamera.new()
var year := 2025
var selected := -1
var playing := false

var _seed: SpinBox
var _river: CheckBox
var _hill: CheckBox
var _coast: CheckBox
var _forces := {}
var _status: Label
var _slider: HSlider
var _year_label: Label
var _stats_label: Label
var _play: Button
var _events: ItemList
var _major_only: CheckBox
var _inspector: RichTextLabel
var _wiki: RichTextLabel
var _wiki_pages: OptionButton
var _tabs: TabContainer
var _legend: VBoxContainer
var _event_rows: Array[CityModel.Event] = []
var _press_pos := Vector2.ZERO
var _ui_scale := 1.0
var _scale_label: Label


func _ready() -> void:
	_build_world()
	_build_ui()
	_load_ui_scale()
	_generate()


# --- UI scale ------------------------------------------------------------------------------

func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	match key.keycode:
		KEY_PLUS, KEY_EQUAL, KEY_KP_ADD:
			_step_ui_scale(1)
		KEY_MINUS, KEY_KP_SUBTRACT:
			_step_ui_scale(-1)


func _step_ui_scale(step: int) -> void:
	var i := UI_SCALES.find(_ui_scale)
	if i < 0:
		i = UI_SCALES.find(1.0)
	_set_ui_scale(UI_SCALES[clampi(i + step, 0, UI_SCALES.size() - 1)])


func _set_ui_scale(s: float) -> void:
	_ui_scale = s
	get_window().content_scale_factor = s
	_scale_label.text = "%d%%" % roundi(s * 100.0)
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS_PATH)
	cfg.set_value("ui", "scale", s)
	cfg.save(SETTINGS_PATH)


func _load_ui_scale() -> void:
	var cfg := ConfigFile.new()
	var s := 1.0
	if cfg.load(SETTINGS_PATH) == OK:
		s = float(cfg.get_value("ui", "scale", 1.0))
	_set_ui_scale(s if UI_SCALES.has(s) else 1.0)


func _build_world() -> void:
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("cfd9df")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("b8c4cc")
	env.environment.ambient_light_energy = 0.6
	env.environment.fog_enabled = true
	env.environment.fog_light_color = Color("cfd9df")
	env.environment.fog_density = 0.00004
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(deg_to_rad(-52), deg_to_rad(-35), 0)
	sun.light_energy = 1.2
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 3000.0
	add_child(sun)
	add_child(renderer)
	camera.ground_height = func(p: Vector2) -> float: return renderer.height(p) if renderer.site != null else 0.0
	add_child(camera)


# --- UI ---------------------------------------------------------------------------------

func _build_ui() -> void:
	var ui := CanvasLayer.new()
	add_child(ui)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(root)

	# Left: parameters
	var left := _panel(root, Vector2(10, 10), Vector2(270, 0))
	left.anchor_bottom = 1.0
	left.offset_bottom = -10                  # full height: scrolls when the UI is scaled up
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left.add_child(scroll)
	var lv := VBoxContainer.new()
	lv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(lv)
	lv.add_child(_title("City generator"))
	var seed_row := HBoxContainer.new()
	lv.add_child(seed_row)
	seed_row.add_child(_label("Seed"))
	_seed = SpinBox.new()
	_seed.max_value = 999999
	_seed.value = CityParams.defaults().seed
	_seed.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	seed_row.add_child(_seed)
	var dice := Button.new()
	dice.text = "Random"
	dice.pressed.connect(func(): _seed.value = randi() % 999999)
	seed_row.add_child(dice)
	lv.add_child(_title("Site"))
	_river = _check(lv, "River", true)
	_hill = _check(lv, "Hill (acropolis / castle)", true)
	_coast = _check(lv, "Sea to the south", false)
	lv.add_child(_title("Forces"))
	for f in ["mercantile", "political", "religious"]:
		var row := HBoxContainer.new()
		lv.add_child(row)
		var l := _label(f.capitalize())
		l.custom_minimum_size.x = 90
		row.add_child(l)
		var s := HSlider.new()
		s.min_value = 0.0
		s.max_value = 1.0
		s.step = 0.05
		s.value = 0.5
		s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(s)
		_forces[f] = s
	var gen := Button.new()
	gen.text = "Generate history"
	gen.pressed.connect(_generate)
	lv.add_child(gen)
	_status = _label("")
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lv.add_child(_status)
	lv.add_child(_title("View"))
	var mode := OptionButton.new()
	for m in MODES:
		mode.add_item(m)
	mode.item_selected.connect(func(i): renderer.set_mode(i); _legend.visible = i > 0)
	lv.add_child(mode)
	var grid := _check(lv, "Show cadastre (relaxed grid)", false)
	grid.toggled.connect(renderer.set_cadastre_visible)
	_legend = VBoxContainer.new()
	_legend.visible = false
	lv.add_child(_legend)
	for i in Eras.LIST.size():
		var row := HBoxContainer.new()
		var sw := ColorRect.new()
		sw.color = CityRenderer.era_color(i)
		sw.custom_minimum_size = Vector2(14, 14)
		row.add_child(sw)
		var l := _label(Eras.LIST[i].name)
		l.add_theme_font_size_override("font_size", 12)
		row.add_child(l)
		_legend.add_child(row)
	var scale_row := HBoxContainer.new()
	lv.add_child(scale_row)
	scale_row.add_child(_label("UI size"))
	for step in [-1, 1]:
		var b := Button.new()
		b.text = "−" if step < 0 else "+"
		b.custom_minimum_size.x = 32
		b.pressed.connect(func(): _step_ui_scale(step))
		scale_row.add_child(b)
	_scale_label = _label("")
	scale_row.add_child(_scale_label)
	var help := _label("Left drag: rotate  ·  Right drag: pan  ·  Wheel: zoom  ·  Click: inspect  ·  + / −: UI size")
	help.add_theme_font_size_override("font_size", 11)
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lv.add_child(help)

	# Bottom: timeline
	var bottom := PanelContainer.new()
	bottom.anchor_top = 1.0
	bottom.anchor_bottom = 1.0
	bottom.anchor_right = 1.0
	bottom.offset_left = 290
	bottom.offset_right = -10                  # full width: stays usable when the UI is scaled up
	bottom.offset_top = -78
	bottom.offset_bottom = -10
	root.add_child(bottom)
	var bv := VBoxContainer.new()
	bottom.add_child(bv)
	var top_row := HBoxContainer.new()
	bv.add_child(top_row)
	_play = Button.new()
	_play.text = "▶ Play"
	_play.pressed.connect(func(): playing = not playing; _play.text = "❚❚ Pause" if playing else "▶ Play")
	top_row.add_child(_play)
	for step in [-100, -10, 10, 100]:
		var b := Button.new()
		b.text = ("%+d" % step)
		b.pressed.connect(func(): _set_year(year + step))
		top_row.add_child(b)
	_year_label = _label("")
	_year_label.add_theme_font_size_override("font_size", 20)
	_year_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_year_label.clip_text = true
	_year_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	top_row.add_child(_year_label)
	_stats_label = _label("")
	_stats_label.clip_text = true
	_stats_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_stats_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stats_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	top_row.add_child(_stats_label)
	_slider = HSlider.new()
	_slider.step = 10
	_slider.value_changed.connect(func(v): _set_year(int(v)))
	bv.add_child(_slider)

	# Right: tabs
	var right := PanelContainer.new()
	right.anchor_left = 1.0
	right.anchor_right = 1.0
	right.anchor_bottom = 1.0
	right.offset_left = -420
	right.offset_right = -10
	right.offset_top = 10
	right.offset_bottom = -88                  # ends above the timeline
	root.add_child(right)
	_tabs = TabContainer.new()
	right.add_child(_tabs)
	var ev_box := VBoxContainer.new()
	ev_box.name = "Events"
	_tabs.add_child(ev_box)
	_major_only = _check(ev_box, "Major events only", false)
	_major_only.toggled.connect(func(_on): _fill_events())
	_events = ItemList.new()
	_events.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_events.item_selected.connect(_on_event_selected)
	ev_box.add_child(_events)
	_inspector = RichTextLabel.new()
	_inspector.name = "Building"
	_inspector.bbcode_enabled = true
	_inspector.text = "Click a building to see its history."
	_tabs.add_child(_inspector)
	var wiki_box := VBoxContainer.new()
	wiki_box.name = "Wiki"
	_tabs.add_child(wiki_box)
	_wiki_pages = OptionButton.new()
	for page in Wiki.pages():
		_wiki_pages.add_item(page.title)
		_wiki_pages.set_item_metadata(_wiki_pages.item_count - 1, page.path)
	_wiki_pages.item_selected.connect(func(i): _show_wiki(_wiki_pages.get_item_metadata(i)))
	_wiki_pages.select(-1)                 # follow the current era until the user picks a page
	wiki_box.add_child(_wiki_pages)
	_wiki = RichTextLabel.new()
	_wiki.bbcode_enabled = true
	_wiki.size_flags_vertical = Control.SIZE_EXPAND_FILL
	wiki_box.add_child(_wiki)


func _panel(root: Control, pos: Vector2, size: Vector2) -> PanelContainer:
	var p := PanelContainer.new()
	p.position = pos
	p.custom_minimum_size = size
	root.add_child(p)
	return p


func _title(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 16)
	return l


func _label(text: String) -> Label:
	var l := Label.new()
	l.text = text
	return l


func _check(parent: Control, text: String, on: bool) -> CheckBox:
	var c := CheckBox.new()
	c.text = text
	c.button_pressed = on
	parent.add_child(c)
	return c


# --- generation & timeline -------------------------------------------------------------------

func _generate() -> void:
	var params := CityParams.defaults()
	params.seed = int(_seed.value)
	params.river = _river.button_pressed
	params.hill = _hill.button_pressed
	params.coast = _coast.button_pressed
	for f in _forces:
		params[f] = _forces[f].value
	var t0 := Time.get_ticks_msec()
	var gen := CityGenerator.new()
	model = gen.generate(params)
	var t1 := Time.get_ticks_msec()
	renderer.build(model, gen.site, gen.cadastre)
	var t2 := Time.get_ticks_msec()
	_status.text = "%d buildings, %d streets, %d events\nsimulated in %d ms, meshed in %d ms" % [
		model.buildings.size(), model.streets.size(), model.events.size(), t1 - t0, t2 - t1]
	_slider.min_value = model.start_year
	_slider.max_value = model.end_year
	selected = -1
	renderer.set_selected(-1)
	camera.target = Vector3(gen.center.x, 0, gen.center.y)
	camera.refresh()
	_fill_events()
	_set_year(model.end_year)


func _set_year(y: int) -> void:
	if model == null:
		return
	year = clampi(y, model.start_year, model.end_year)
	_slider.set_value_no_signal(year)
	renderer.set_year(year)
	var s := model.sample_at(year)
	_year_label.text = "%s  ·  %s" % [_fmt_year(year), s.get("era", "")]
	_stats_label.text = "pop %s   M %.2f  P %.2f  R %.2f" % [_fmt_int(s.get("population", 0)), s.get("m", 0), s.get("p", 0), s.get("r", 0)]
	_mark_events()
	if selected >= 0:
		_inspect(selected)
	var era := Eras.at(year)
	if _wiki_pages.selected < 0 or _wiki_pages.get_item_metadata(_wiki_pages.selected).begins_with("res://wiki/eras/"):
		_select_wiki("res://wiki/" + era.wiki)


func _process(delta: float) -> void:
	if playing and model != null:
		if year >= model.end_year:
			playing = false
			_play.text = "▶ Play"
		else:
			_set_year(year + 10)


static func _fmt_year(y: int) -> String:
	return "%d BC" % -y if y < 0 else "AD %d" % y


static func _fmt_int(v: float) -> String:
	var s := str(int(v))
	var out := ""
	for i in s.length():
		if i > 0 and (s.length() - i) % 3 == 0:
			out += "'"
		out += s[i]
	return out


# --- events --------------------------------------------------------------------------------------

func _fill_events() -> void:
	_events.clear()
	_event_rows.clear()
	for e in model.events:
		if _major_only.button_pressed and not e.major:
			continue
		var idx := _events.add_item("%s  %s" % [_fmt_year(e.year), e.text])
		if e.major:
			_events.set_item_custom_fg_color(idx, Color("ffd479"))
		_event_rows.append(e)
	_mark_events()


func _mark_events() -> void:
	var last := -1
	for i in _event_rows.size():
		var future := _event_rows[i].year > year
		var c := Color(1, 1, 1, 0.35) if future else (Color("ffd479") if _event_rows[i].major else Color.WHITE)
		_events.set_item_custom_fg_color(i, c)
		if not future:
			last = i
	if last >= 0:
		_events.select(last)               # highlight the latest past event (no signal emitted)
		_events.call_deferred("ensure_current_is_visible")


func _on_event_selected(i: int) -> void:
	var e := _event_rows[i]
	_set_year(e.year)
	if not e.building_ids.is_empty():
		_select(e.building_ids[0])


# --- picking & inspector ---------------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_press_pos = event.position
		elif event.position.distance_to(_press_pos) < 4.0:
			var origin := camera.project_ray_origin(event.position)
			var dir := camera.project_ray_normal(event.position)
			_select(renderer.pick(origin, dir, year))


func _select(id: int) -> void:
	selected = id
	renderer.set_selected(id)
	if id >= 0:
		_inspect(id)
		_tabs.current_tab = 1


func _inspect(id: int) -> void:
	var b := model.buildings[id]
	var cur := b.current(year)
	var t := "[font_size=18][b]%s[/b][/font_size]\n" % (b.name if b.name != "" else (cur.type if cur else b.versions[0].type).replace("_", " ").capitalize())
	t += "Footprint %.0f × %.0f m  ·  built %s" % [b.size.x, b.size.y, _fmt_year(b.built)]
	if b.removed != CityModel.FOREVER:
		t += "  ·  gone %s" % _fmt_year(b.removed)
	t += "\n\n[b]History (palimpsest)[/b]\n"
	for v in b.versions:
		var line := "[b]%s[/b]  %s — %s%s\n    [i]%s[/i]" % [_fmt_year(v.year), Eras.by_id(v.era).get("name", v.era),
			v.type.replace("_", " "), (", %d floor%s" % [v.floors, "" if v.floors == 1 else "s"]) if v.floors > 0 else "", v.note]
		if v == cur:
			line = "[color=#ffd479]▶ " + line + "[/color]"
		t += line + "\n"
	_inspector.text = t


# --- wiki ------------------------------------------------------------------------------------------------

func _select_wiki(path: String) -> void:
	for i in _wiki_pages.item_count:
		if _wiki_pages.get_item_metadata(i) == path:
			if _wiki_pages.selected != i:
				_wiki_pages.select(i)
				_show_wiki(path)
			return


func _show_wiki(path: String) -> void:
	_wiki.text = Wiki.to_bbcode(Wiki.load_page(path))
