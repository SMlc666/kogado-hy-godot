class_name KogadoHyMainPlayer
extends Control

## Standalone Kogado Hy / Symphonic Rain Player (100% Original-Faithful Slice A AVG).
## ZERO self-implemented game UI widgets: everything inside the 640x480 viewport renders
## exclusively through UrgalFramebuffer + HySurfaceRenderer + HyBitmapFont from original
## SR.pak / EvBG.pak / EvCG.pak bitmaps at exact SR.exe DFM coordinates.
## External host debugging is isolated in F12 UrgalInspector.

enum AppState { TITLE, AVG, MUSICU_STUB }

var framebuffer: UrgalFramebuffer = null
var inspector: UrgalInspector = null

var vfs: UrgalVFS = UrgalVFS.new()
var clock: UrgalSampleAudioClock = UrgalSampleAudioClock.new()
var input_bus: UrgalInputBus = UrgalInputBus.new()
var saves: UrgalSaveSandbox = UrgalSaveSandbox.new()
var engine: UrgalKogadoHyEngine = UrgalKogadoHyEngine.new()
var surface_renderer: HySurfaceRenderer = HySurfaceRenderer.new()
var audio_mgr: HyAudioManager = HyAudioManager.new()

var app_state: int = AppState.TITLE
var title_modal: String = ""       # "", "side", "exit"
var title_hovered: String = "start"
var title_pressed: String = ""

# AVG interactive state
var avg_mes_visible: bool = true
var avg_auto_mode: bool = false
var avg_skip_mode: bool = false
var avg_hovered_btn: String = ""
var avg_selected_choice: int = 0
var avg_visible_chars: float = 0.0
var avg_anim_accum: float = 0.0
var avg_anim_tick: int = 0
var avg_auto_accum: float = 0.0
var avg_skip_accum: float = 0.0
var avg_current_script: String = "scr0001"
var avg_dirty: bool = true

const TYPEWRITER_CPS := 38.0
const AUTO_ADVANCE_DELAY := 1.8
const SKIP_ADVANCE_DELAY := 0.06


var _initialized: bool = false


func _ensure_initialized() -> void:
	if _initialized:
		return
	_initialized = true
	framebuffer = UrgalFramebuffer.new()
	framebuffer.name = "Framebuffer"
	add_child(framebuffer)
	inspector = UrgalInspector.new()
	inspector.name = "Inspector"
	add_child(inspector)
	add_child(audio_mgr)
	saves.configure("symphonic_rain", "user://urgal_saves")
	engine.bind_core(vfs, clock, null, input_bus, saves)
	surface_renderer.configure(vfs, framebuffer)
	inspector.attach_engine(engine)


func _ready() -> void:
	_ensure_initialized()
	var sr_dir := OS.get_environment("KOGADO_SR_DIR")
	if sr_dir != "" and not engine.is_booted:
		boot_game(sr_dir)


func boot_game(sr_dir: String) -> Error:
	_ensure_initialized()
	var err := engine.boot(sr_dir)
	if err != OK:
		return err
	audio_mgr.codec = engine.codec
	audio_mgr.vfs = vfs
	_connect_vm_signals()
	enter_title()
	return OK


func _connect_vm_signals() -> void:
	if engine.vm == null:
		return
	if not engine.vm.dialogue_emitted.is_connected(_on_vm_dialogue):
		engine.vm.dialogue_emitted.connect(_on_vm_dialogue)
	if not engine.vm.choice_presented.is_connected(_on_vm_choice):
		engine.vm.choice_presented.connect(_on_vm_choice)
	if not engine.vm.stage_command.is_connected(_on_vm_stage):
		engine.vm.stage_command.connect(_on_vm_stage)
	if not engine.vm.audio_command.is_connected(_on_vm_audio):
		engine.vm.audio_command.connect(_on_vm_audio)
	if not engine.vm.scene_requested.is_connected(_on_vm_scene):
		engine.vm.scene_requested.connect(_on_vm_scene)


func enter_title() -> void:
	app_state = AppState.TITLE
	title_modal = ""
	title_hovered = "start"
	title_pressed = ""
	surface_renderer.render_title_screen(title_hovered, title_pressed, title_modal)


func start_new_game(script_name: String = "scr0001") -> bool:
	if vfs == null or not vfs.exists("Script/" + script_name):
		return false
	var raw := vfs.read_bytes("Script/" + script_name)
	if not engine.vm.load_script(raw):
		return false
	avg_current_script = script_name
	app_state = AppState.AVG
	avg_mes_visible = true
	avg_auto_mode = false
	avg_skip_mode = false
	avg_selected_choice = 0
	avg_visible_chars = 0.0
	avg_dirty = true
	_step_vm_until_pause(256, true)
	_render_current_state()
	return true


func _step_vm_until_pause(max_steps: int = 64, skip_waits: bool = false) -> void:
	if engine.vm == null:
		return
	for _w in range(8 if skip_waits else 1):
		engine.vm.run_steps(max_steps, false, false)
		if not skip_waits or engine.vm.waiting_click or engine.vm.waiting_choice or engine.vm.halted:
			break
		if engine.vm.wait_timer_ms > 0:
			engine.vm.wait_timer_ms = 0
		else:
			break
	avg_dirty = true


func _process(delta: float) -> void:
	if app_state != AppState.AVG or engine.vm == null:
		return

	# Tick VM wait timer
	if engine.vm.wait_timer_ms > 0:
		engine.vm.tick_wait(int(delta * 1000.0))
		if engine.vm.wait_timer_ms == 0:
			_step_vm_until_pause(64)

	# Typewriter reveal
	var total_chars := engine.vm.message_buffer.length()
	if avg_visible_chars < float(total_chars):
		avg_visible_chars = minf(float(total_chars), avg_visible_chars + delta * TYPEWRITER_CPS)
		avg_dirty = true

	# MesWait / Auto / Skip animation tick (approx 20Hz)
	avg_anim_accum += delta
	if avg_anim_accum >= 0.05:
		avg_anim_accum -= 0.05
		avg_anim_tick += 1
		if engine.vm.waiting_click or avg_auto_mode or avg_skip_mode:
			avg_dirty = true

	# Auto & Skip progression
	if engine.vm.waiting_click and not engine.vm.waiting_choice:
		if avg_skip_mode:
			avg_skip_accum += delta
			if avg_skip_accum >= SKIP_ADVANCE_DELAY:
				avg_skip_accum = 0.0
				advance_or_confirm()
		elif avg_auto_mode and avg_visible_chars >= float(total_chars):
			avg_auto_accum += delta
			if avg_auto_accum >= AUTO_ADVANCE_DELAY:
				avg_auto_accum = 0.0
				advance_or_confirm()

	if avg_dirty:
		_render_current_state()


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var ke := event as InputEventKey
		if ke.keycode == KEY_F12:
			inspector.visible = not inspector.visible
			return
		_handle_key(ke.keycode)
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		handle_logical_move(framebuffer.screen_to_logical(mm.position))
	elif event is InputEventMouseButton and event.pressed:
		var mb := event as InputEventMouseButton
		handle_logical_click(framebuffer.screen_to_logical(mb.position), mb.button_index)


func handle_logical_move(logical_pos: Vector2i) -> void:
	if app_state == AppState.TITLE:
		var hit := surface_renderer.hit_test_title(logical_pos, title_modal)
		if hit != title_hovered:
			title_hovered = hit
			surface_renderer.render_title_screen(title_hovered, title_pressed, title_modal)
	elif app_state == AppState.AVG:
		var st := build_avg_render_state()
		var hit := surface_renderer.hit_test_avg(logical_pos, st)
		var new_btn := String(hit.get("id", "")) if String(hit.get("type", "")) == "button" else ""
		var changed := false
		if new_btn != avg_hovered_btn:
			avg_hovered_btn = new_btn
			changed = true
		if String(hit.get("type", "")) == "choice":
			var idx := int(hit.get("index", 0))
			if idx != avg_selected_choice:
				avg_selected_choice = idx
				changed = true
		if changed:
			avg_dirty = true
			_render_current_state()


func handle_logical_click(logical_pos: Vector2i, button: int = MOUSE_BUTTON_LEFT) -> String:
	if app_state == AppState.TITLE:
		if button == MOUSE_BUTTON_RIGHT and title_modal != "":
			title_modal = ""
			surface_renderer.render_title_screen(title_hovered, "", title_modal)
			return "modal_cancel"
		var hit := surface_renderer.hit_test_title(logical_pos, title_modal)
		if title_modal == "":
			match hit:
				"start":
					title_modal = "side"
					title_hovered = "dacapo"
					surface_renderer.render_title_screen(title_hovered, "", title_modal)
					return "open_side"
				"load":
					load_slot(0)
					return "load"
				"exit":
					title_modal = "exit"
					title_hovered = "no"
					surface_renderer.render_title_screen(title_hovered, "", title_modal)
					return "open_exit"
		elif title_modal == "side":
			if hit == "dacapo" or hit == "alfine":
				start_new_game("scr0001")
				return "start_" + hit
		elif title_modal == "exit":
			if hit == "no":
				title_modal = ""
				surface_renderer.render_title_screen(title_hovered, "", title_modal)
				return "exit_cancel"
			elif hit == "yes":
				return "exit_confirm"
		return hit

	elif app_state == AppState.AVG:
		if button == MOUSE_BUTTON_RIGHT:
			avg_mes_visible = not avg_mes_visible
			avg_dirty = true
			_render_current_state()
			return "toggle_hide"
		if not avg_mes_visible:
			avg_mes_visible = true
			avg_dirty = true
			_render_current_state()
			return "restore_mes"
		var st := build_avg_render_state()
		var hit := surface_renderer.hit_test_avg(logical_pos, st)
		match String(hit.get("type", "")):
			"button":
				var bid := String(hit.get("id", ""))
				if bid == "hide":
					avg_mes_visible = false
				elif bid == "auto":
					avg_auto_mode = not avg_auto_mode
					if avg_auto_mode: avg_skip_mode = false
				elif bid == "skip":
					avg_skip_mode = not avg_skip_mode
					if avg_skip_mode: avg_auto_mode = false
				avg_dirty = true
				_render_current_state()
				return "btn_" + bid
			"choice":
				var cidx := int(hit.get("index", 0))
				avg_selected_choice = cidx
				engine.vm.submit_choice(cidx)
				_step_vm_until_pause(256, true)
				_render_current_state()
				return "choice_%d" % cidx
			"advance":
				advance_or_confirm()
				return "advance"
	return ""


func advance_or_confirm() -> void:
	if app_state != AppState.AVG or engine.vm == null:
		return
	if engine.vm.waiting_choice:
		engine.vm.submit_choice(avg_selected_choice)
		_step_vm_until_pause(256, true)
		_render_current_state()
		return
	var total_chars := engine.vm.message_buffer.length()
	if avg_visible_chars < float(total_chars):
		avg_visible_chars = float(total_chars)
		avg_dirty = true
		_render_current_state()
		return
	if engine.vm.waiting_click:
		engine.vm.resume_click()
		_step_vm_until_pause(256, true)
		_render_current_state()


func _handle_key(keycode: int) -> void:
	if app_state == AppState.TITLE:
		if keycode == KEY_ENTER or keycode == KEY_SPACE or keycode == KEY_Z:
			if title_modal == "":
				title_modal = "side"
				title_hovered = "dacapo"
				surface_renderer.render_title_screen(title_hovered, "", title_modal)
			elif title_modal == "side":
				start_new_game("scr0001")
		elif keycode == KEY_ESCAPE and title_modal != "":
			title_modal = ""
			surface_renderer.render_title_screen(title_hovered, "", title_modal)
	elif app_state == AppState.AVG:
		match keycode:
			KEY_ENTER, KEY_SPACE, KEY_Z:
				advance_or_confirm()
			KEY_UP:
				if engine.vm.waiting_choice and engine.vm.active_choices.size() > 0:
					avg_selected_choice = posmod(avg_selected_choice - 1, engine.vm.active_choices.size())
					_render_current_state()
			KEY_DOWN:
				if engine.vm.waiting_choice and engine.vm.active_choices.size() > 0:
					avg_selected_choice = posmod(avg_selected_choice + 1, engine.vm.active_choices.size())
					_render_current_state()
			KEY_A:
				avg_auto_mode = not avg_auto_mode
				_render_current_state()
			KEY_CTRL:
				avg_skip_mode = not avg_skip_mode
				_render_current_state()
			KEY_ESCAPE, KEY_H:
				avg_mes_visible = not avg_mes_visible
				_render_current_state()


func build_avg_render_state() -> Dictionary:
	return {
		"bg_id": engine.vm.active_bg if engine.vm != null else -2,
		"chars": engine.vm.active_chars if engine.vm != null else [-1, -1, -1],
		"novel_mode": engine.vm.novel_mode if engine.vm != null else false,
		"mes_visible": avg_mes_visible,
		"message": engine.vm.message_buffer if engine.vm != null else "",
		"visible_chars": int(avg_visible_chars),
		"waiting_click": engine.vm.waiting_click if engine.vm != null else false,
		"choices": engine.vm.active_choices if engine.vm != null else PackedStringArray(),
		"selected_choice": avg_selected_choice,
		"hovered_btn": avg_hovered_btn,
		"auto_mode": avg_auto_mode,
		"skip_mode": avg_skip_mode,
		"anim_tick": avg_anim_tick,
		"date_month": engine.vm.date_month if engine.vm != null else 0,
		"date_day": engine.vm.date_day if engine.vm != null else 0,
		"time_hour": engine.vm.time_hour if engine.vm != null else -1,
		"time_minute": engine.vm.time_minute if engine.vm != null else -1,
	}


func _render_current_state() -> void:
	if app_state == AppState.TITLE:
		surface_renderer.render_title_screen(title_hovered, title_pressed, title_modal)
	elif app_state == AppState.AVG:
		surface_renderer.render_avg_frame(build_avg_render_state())
		avg_dirty = false


func _on_vm_dialogue(_speaker: String, _text: String) -> void:
	avg_visible_chars = 0.0
	avg_dirty = true


func _on_vm_choice(_choices: PackedStringArray) -> void:
	avg_selected_choice = 0
	avg_dirty = true


func _on_vm_stage(_cmd: String, _args: Array) -> void:
	avg_dirty = true


func _on_vm_audio(cmd: String, args: Array) -> void:
	if cmd == "BGM_PLAY" and not args.is_empty():
		var bgm_id := int(args[0])
		var bgm_path := engine.game_dir + ("/BGM/Track%02d.bgm" % bgm_id)
		if FileAccess.file_exists(bgm_path):
			var raw := FileAccess.get_file_as_bytes(bgm_path)
			if raw.size() > 16 and raw.slice(0, 4).get_string_from_ascii() == "ADP1":
				var wav := audio_mgr.decode_adp1_to_wav(raw.slice(0, mini(raw.size(), 16 + 44100 * 4)), true)
				if wav != null:
					audio_mgr.bgm_player.stream = wav
					audio_mgr.bgm_player.play()
	elif cmd == "BGM_STOP":
		audio_mgr.bgm_player.stop()


func _on_vm_scene(script_name: String) -> void:
	if not script_name.is_empty() and vfs.exists("Script/" + script_name):
		start_new_game(script_name)


func save_slot(slot_idx: int) -> Error:
	var packed := HySaveFormat.build_slot(engine.codec, engine.vm.date_month, engine.vm.date_day, engine.vm.time_hour, engine.vm.time_minute, engine.vm.rain_level, engine.vm.script_id, engine.vm.pc)
	return saves.write_bytes_atomic("SR%02d.sav" % clampi(slot_idx, 0, 99), packed)


func load_slot(slot_idx: int) -> bool:
	var fname := "SR%02d.sav" % clampi(slot_idx, 0, 99)
	if not saves.has_file(fname):
		return false
	var raw := saves.read_bytes(fname)
	return not HySaveFormat.parse_slot(engine.codec, raw).is_empty()
