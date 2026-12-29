extends SceneTree
## Standalone two-player server. Run with --headless --script network/serve.gd.
var room := preload("res://network/room.gd").new()

func _initialize() -> void:
	if room.listen(true,"--loopback" in OS.get_cmdline_user_args())!=OK:
		push_error("Cannot bind the game server on UDP port %d."%room.port)
		quit(1)
	else:
		print("Double Touch  ·  Waiting for a lobby on UDP ",room.port)

func _physics_process(_delta: float) -> bool:
	room.tick()
	return false

func _finalize() -> void:
	room.close()
