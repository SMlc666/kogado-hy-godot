class_name KogadoHyMainPlayer
extends Control

## Pure Original-Faithful Kogado Hy / Symphonic Rain Host (Godot 4.7).
## ZERO self-implemented game UI widgets: renders strictly through a 640x480 UrgalFramebuffer
## using original SR.pak / EvBG.pak / EvCG.pak bitmaps. Only external F12 UrgalInspector is host UI.

var vfs: UrgalVFS = UrgalVFS.new()
var clock: UrgalSampleAudioClock = UrgalSampleAudioClock.new()
var input_bus: UrgalInputBus = UrgalInputBus.new()
var saves: UrgalSaveSandbox = UrgalSaveSandbox.new()
var compositor: UrgalLayerCompositor = null
var framebuffer: UrgalFramebuffer = null
var surface_renderer: HySurfaceRenderer = null
var audio_mgr: HyAudioManager = null
var inspector: UrgalInspector = null
var engine: UrgalKogadoHyEngine = UrgalKogadoHyEngine.new()


func _ready() -> void:
	_ensure_hal_nodes()
	var game_dir := _parse_game_dir()
	if game_dir != "":
		boot_game(game_dir)


func _ensure_hal_nodes() -> void:
	if framebuffer == null:
		framebuffer = UrgalFramebuffer.new()
		framebuffer.name = "OriginalFramebuffer640x480"
		add_child(framebuffer)
	if compositor == null:
		compositor = UrgalLayerCompositor.new()
		compositor.name = "LayerCompositor"
		add_child(compositor)
	if audio_mgr == null:
		audio_mgr = HyAudioManager.new()
		audio_mgr.name = "HyAudioManager"
		add_child(audio_mgr)
	if inspector == null:
		inspector = UrgalInspector.new()
		inspector.name = "UrgalInspector"
		add_child(inspector)
	if surface_renderer == null:
		surface_renderer = HySurfaceRenderer.new()


func boot_game(game_dir: String) -> Error:
	_ensure_hal_nodes()
	saves.configure("symphonic_rain")
	engine.bind_core(vfs, clock, compositor, input_bus, saves)
	var err := engine.boot(game_dir)
	if err != OK:
		return err
	audio_mgr.configure(engine.codec, vfs)
	surface_renderer.configure(vfs, framebuffer)
	inspector.attach_engine(engine)
	# Render original SR.pak TitleBack onto 640x480 framebuffer (100% original graphics)
	surface_renderer.composite_original_title()
	engine.vm.run_steps(300, true)
	return OK


func save_slot(slot_idx: int) -> Error:
	if engine.codec == null or engine.vm == null:
		return ERR_UNAVAILABLE
	var blob := HySaveFormat.build_slot(
		engine.codec,
		engine.vm.date_month,
		engine.vm.date_day,
		engine.vm.time_hour,
		engine.vm.time_minute,
		engine.stage.rain_intensity if engine.stage != null else 0,
		engine.vm.script_id,
		engine.vm.pc
	)
	return saves.write_bytes_atomic("SR%02d.sav" % slot_idx, blob)


func _unhandled_input(event: InputEvent) -> void:
	if not engine.is_booted:
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		var logical_pos := framebuffer.screen_to_logical(mb.position)
		if logical_pos.x >= 0 and mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			engine.vm.resume_click()
			engine.vm.run_steps(100, false)
	else:
		var ev := input_bus.dispatch_event(event)
		if ev["type"] == "action" and ev["action"] == "advance" and ev["pressed"]:
			engine.vm.resume_click()
			engine.vm.run_steps(100, false)


static func _parse_game_dir() -> String:
	var env_dir := OS.get_environment("KOGADO_SR_DIR")
	if env_dir != "":
		return env_dir
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--game-dir="):
			return arg.substr("--game-dir=".length())
	return ""
