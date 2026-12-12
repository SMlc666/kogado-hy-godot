extends SceneTree

func _initialize() -> void:
	print("=== Standalone kogado-hy-godot Live Verification (Godot 4.7) ===")
	var sr_dir := OS.get_environment("KOGADO_SR_DIR")
	assert(sr_dir != "", "Set KOGADO_SR_DIR to Symphonic Rain SR directory")
	assert(ClassDB.class_exists("UrgalHyCodec"), "UrgalHyCodec GDExtension not loaded!")

	var main_scene := load("res://scenes/main.tscn") as PackedScene
	assert(main_scene != null, "Failed to load res://scenes/main.tscn")
	var player := main_scene.instantiate() as KogadoHyMainPlayer
	root.add_child(player)
	assert(player.boot_game(sr_dir) == OK, "Standalone boot_game failed")
	assert(player.engine.vm.dialogue_log.size() > 0, "Expected opening dialogue")
	print("[PASS] Standalone AVG boot: first='%s'" % String(player.engine.vm.dialogue_log[0]["text"]))

	# Verify Musicu SR01 exact score 69,497
	assert(player.engine.load_song("SR01"), "Failed to load SR01")
	var res := player.engine.musicu.simulate_perfect_autoplay()
	assert(int(res["score"]) == 69497 and int(res["gauge"]) == 59, "SR01 score mismatch: %s" % str(res))
	print("[PASS] Standalone Musicu SR01 perfect score = %d (gauge=%d/59)" % [res["score"], res["gauge"]])

	# Verify shaders
	for s in ["res://shaders/rain.gdshader", "res://shaders/ripple.gdshader", "res://shaders/halo.gdshader"]:
		var sh := load(s) as Shader
		assert(sh != null and not sh.code.is_empty(), "Shader missing: " + s)
	print("[PASS] Standalone Sreffect shaders (rain, ripple, halo) verified")


	# Verify HyAudioManager live ADP1 -> AudioStreamWAV & Key.pak keysound pool
	var adp_bytes := FileAccess.get_file_as_bytes(sr_dir.rstrip("/") + "/Song/SR01/song.adp").slice(0, 16 + 44100)
	var wav := player.audio_mgr.decode_adp1_to_wav(adp_bytes, true)
	assert(wav != null and wav.mix_rate == 44100 and wav.stereo == true and wav.data.size() > 0, "ADP1->WAV failed")
	var loaded_keys := player.audio_mgr.preload_keysounds_from_pak(sr_dir.rstrip("/") + "/Song/SR01/Key.pak", 32)
	assert(loaded_keys == 32, "Expected 32 preloaded keysounds, got %d" % loaded_keys)
	assert(player.save_slot(0) == OK and player.saves.has_file("SR00.sav"), "save_slot(0) failed")
	assert(player.start_musicu_song("SR01") and player.musicu_ui.visible, "start_musicu_song failed")
	player.musicu_ui.stop_song()
	print("[PASS] Standalone HyAudioManager (ADP1->WAV, 32 keysounds), SaveSlot, MusicuStageUI verified")

	player.queue_free()
	print("[ALL PASS] Standalone kogado-hy-godot Live Verification!")
	quit(0)
