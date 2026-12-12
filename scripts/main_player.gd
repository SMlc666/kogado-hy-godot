class_name KogadoHyMainPlayer
extends Control

var vfs: UrgalVFS = UrgalVFS.new()
var clock: UrgalSampleAudioClock = UrgalSampleAudioClock.new()
var input_bus: UrgalInputBus = UrgalInputBus.new()
var saves: UrgalSaveSandbox = UrgalSaveSandbox.new()
var compositor: UrgalLayerCompositor = null
var engine: UrgalKogadoHyEngine = UrgalKogadoHyEngine.new()

@onready var dialogue_label: Label = $Overlay/DialogueBox/DialogueLabel
@onready var speaker_label: Label = $Overlay/DialogueBox/SpeakerLabel

func _ready() -> void:
	compositor = UrgalLayerCompositor.new()
	compositor.name = "StageCompositor"
	add_child(compositor)
	move_child(compositor, 0)
	saves.configure("symphonic_rain")
	engine.bind_core(vfs, clock, compositor, input_bus, saves)

	var game_dir := _parse_game_dir()
	if game_dir != "":
		boot_game(game_dir)
	elif dialogue_label != null:
		dialogue_label.text = "Kogado Hy Godot 4.7 Runtime Ready.\nRun ./play.sh /path/to/SymphonicRain/SR"

func boot_game(game_dir: String) -> Error:
	if engine.vfs == null:
		saves.configure("symphonic_rain")
		engine.bind_core(vfs, clock, compositor, input_bus, saves)
	var err := engine.boot(game_dir)
	if err != OK:
		return err
	engine.vm.dialogue_emitted.connect(_on_dialogue)
	engine.vm.run_steps(300, true)
	return OK

func _on_dialogue(spk: String, txt: String) -> void:
	if speaker_label != null:
		speaker_label.text = spk
	if dialogue_label != null:
		dialogue_label.text = txt

func _unhandled_input(event: InputEvent) -> void:
	if not engine.is_booted:
		return
	var ev := input_bus.dispatch_event(event)
	if ev["type"] == "action" and ev["action"] == "advance" and ev["pressed"]:
		engine.vm.resume_click()
		engine.vm.run_steps(300, true)

static func _parse_game_dir() -> String:
	var env_dir := OS.get_environment("KOGADO_SR_DIR")
	if env_dir != "":
		return env_dir
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--game-dir="):
			return arg.substr("--game-dir=".length())
	return ""
