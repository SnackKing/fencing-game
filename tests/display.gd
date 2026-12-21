extends SceneTree
func _initialize() -> void:
	call_deferred("exercise")
func exercise() -> void:
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.prefs.data.resolution = 2
	game.start(4,4)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
	root.content_scale_size = Vector2i(1920,1080)
	var samples := PackedInt64Array()
	var prev := Time.get_ticks_usec()
	for i in 430:
		await process_frame
		var now := Time.get_ticks_usec()
		if i>=70: samples.append(now-prev)
		prev = now
	samples.sort()
	print("3D render target ",root.get_texture().get_size()," Window ",root.size," frames ",samples.size()," median ",samples[180]," us p95 ",samples[342]," us p99 ",samples[356]," us")
	print("FPS ",Engine.get_frames_per_second()," avg sim us ",game.cost," voices ",DisplayServer.tts_get_voices_for_language("fr").size())
	game.shutdown()
