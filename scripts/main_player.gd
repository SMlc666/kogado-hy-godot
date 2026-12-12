class_name KogadoHyMainPlayer
extends Control

## Full Playable Kogado Hy / Symphonic Rain Runtime Host (Godot 4.7).
## States: TITLE -> AVG -> MUSICU -> GALLERY -> SAVE_LOAD, plus F12 UrgalInspector.

enum Mode { TITLE, AVG, MUSICU, GALLERY, SAVE_LOAD }

var mode: Mode = Mode.TITLE
var vfs: UrgalVFS = UrgalVFS.new()
var clock: UrgalSampleAudioClock = UrgalSampleAudioClock.new()
var input_bus: UrgalInputBus = UrgalInputBus.new()
var saves: UrgalSaveSandbox = UrgalSaveSandbox.new()
var text_renderer: UrgalTextRenderer = UrgalTextRenderer.new()
var compositor: UrgalLayerCompositor = null
var audio_mgr: HyAudioManager = null
var musicu_ui: HyMusicuStageUI = null
var inspector: UrgalInspector = null
var engine: UrgalKogadoHyEngine = UrgalKogadoHyEngine.new()
var backlog: Array[String] = []

@onready var dialogue_label: Label = $Overlay/DialogueBox/DialogueLabel
@onready var speaker_label: Label = $Overlay/DialogueBox/SpeakerLabel
@onready var title_menu: Control = get_node_or_null("Overlay/TitleMenu")


func _ready() -> void:
	compositor = UrgalLayerCompositor.new()
	compositor.name = "StageCompositor"
	add_child(compositor)
	move_child(compositor, 0)

	audio_mgr = HyAudioManager.new()
	audio_mgr.name = "HyAudioManager"
	add_child(audio_mgr)

	musicu_ui = HyMusicuStageUI.new()
	musicu_ui.name = "MusicuStageUI"
	musicu_ui.visible = false
	musicu_ui.song_finished.connect(_on_musicu_finished)
	add_child(musicu_ui)

	inspector = UrgalInspector.new()
	inspector.name = "UrgalInspector"
	add_child(inspector)

	saves.configure("symphonic_rain")
	engine.bind_core(vfs, clock, compositor, input_bus, saves)

	var game_dir := _parse_game_dir()
	if game_dir != "":
		boot_game(game_dir)
	elif dialogue_label != null:
		dialogue_label.text = "Symphonic Rain (Kogado Hy Godot 4.7)\nRun ./play.sh /path/to/SR | F12: Inspector"


func _ensure_children() -> void:
	if audio_mgr == null:
		audio_mgr = HyAudioManager.new()
		audio_mgr.name = "HyAudioManager"
		add_child(audio_mgr)
	if musicu_ui == null:
		musicu_ui = HyMusicuStageUI.new()
		musicu_ui.name = "MusicuStageUI"
		musicu_ui.visible = false
		musicu_ui.song_finished.connect(_on_musicu_finished)
		add_child(musicu_ui)

func boot_game(game_dir: String) -> Error:
	_ensure_children()
	if engine.vfs == null:
		saves.configure("symphonic_rain")
		engine.bind_core(vfs, clock, compositor, input_bus, saves)
	var err := engine.boot(game_dir)
	if err != OK:
		return err
	if audio_mgr != null:
		audio_mgr.configure(engine.codec, vfs)
	if inspector != null:
		inspector.attach_engine(engine)
	if not engine.vm.dialogue_emitted.is_connected(_on_dialogue):
		engine.vm.dialogue_emitted.connect(_on_dialogue)
	if not engine.vm.rhythm_triggered.is_connected(_on_rhythm_triggered):
		engine.vm.rhythm_triggered.connect(_on_rhythm_triggered)
	mode = Mode.AVG
	if title_menu != null:
		title_menu.visible = false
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


func start_musicu_song(song_code: String) -> bool:
	if not engine.load_song(song_code):
		return false
	mode = Mode.MUSICU
	if musicu_ui != null:
		musicu_ui.visible = true
		clock.enable_manual_mode(0.0)
		musicu_ui.start_song(engine.musicu, clock, audio_mgr)
	return true


func _on_dialogue(spk: String, txt: String) -> void:
	backlog.append((spk + ": " if spk != "" else "") + txt)
	if backlog.size() > 200:
		backlog.pop_front()
	text_renderer.set_text(txt)
	if speaker_label != null:
		speaker_label.text = spk
	if dialogue_label != null:
		dialogue_label.text = text_renderer.reveal_all()


func _on_rhythm_triggered(song_id: int) -> void:
	start_musicu_song("SR%02d" % clampi(song_id, 1, 18))


func _on_musicu_finished(summary: Dictionary) -> void:
	mode = Mode.AVG
	if musicu_ui != null:
		musicu_ui.visible = false
	if engine.vm != null:
		engine.vm.submit_rhythm_result(bool(summary.get("passed", false)), int(summary.get("score", 0)))


func _unhandled_input(event: InputEvent) -> void:
	if not engine.is_booted:
		return
	var ev := input_bus.dispatch_event(event)
	if mode == Mode.MUSICU and ev["type"] == "rhythm" and ev["pressed"] and musicu_ui != null:
		musicu_ui.handle_lane_press(int(ev["lane"]))
	elif mode == Mode.AVG and ev["type"] == "action" and ev["action"] == "advance" and ev["pressed"]:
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
