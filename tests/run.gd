extends SceneTree
const Command = preload("res://controllers/command.gd")
var failed := 0
var count := 0

func check(condition: bool, label: String) -> void:
	count += 1
	if not condition:
		failed += 1
		push_error(label)

func _initialize() -> void:
	check(Engine.physics_ticks_per_second == 240, "fixed tick")
	check(Command.new().state().has("tick"), "command serialization")
	preload("res://tests/weapon.gd").new().run(check)
	preload("res://tests/contact.gd").new().run(check)
	preload("res://tests/parry.gd").new().run(check)
	preload("res://tests/parry_lines.gd").new().run(check)
	preload("res://tests/pressure.gd").new().run(check)
	preload("res://tests/controls.gd").new().run(check)
	preload("res://tests/blade_work.gd").new().run(check)
	preload("res://tests/tutorial.gd").new().run(check)
	preload("res://tests/body.gd").new().run(check)
	preload("res://tests/balance.gd").new().run(check)
	preload("res://tests/attacks.gd").new().run(check)
	preload("res://tests/novice.gd").new().run(check)
	preload("res://tests/opponent.gd").new().run(check)
	preload("res://tests/sandbox.gd").new().run(check)
	preload("res://tests/rules.gd").new().run(check)
	preload("res://tests/edges.gd").new().run(check)
	preload("res://tests/audio.gd").new().run(check)
	preload("res://tests/review.gd").new().run(check)
	print(count, " checks, ", failed, " failures")
	quit(int(failed > 0))
