extends SceneTree
var game
func _initialize() -> void:
	call_deferred("preview")
func capture(key: String) -> void:
	for i in 12: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://.tools/"+key+".png")
func preview() -> void:
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	await capture("home")
	game.start(2,0)
	await capture("practice")
	game.start(-1,2)
	game.ref.enter("Fence",0.4,"Allez !")
	await capture("fence")
	game.pause()
	game.menu.settings("Pause")
	await capture("settings")
	game.shutdown()
