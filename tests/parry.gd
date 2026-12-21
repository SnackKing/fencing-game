extends RefCounted
const World = preload("res://simulation/world.gd")
const Command = preload("res://controllers/command.gd")

# Identical incoming thrust, changing only the timing of the defender's hand
# and point sweep. Use real body capsules, spring closure and weapon dynamics.
func exchange(sweep_tick: int) -> Dictionary:
	var world := World.new()
	for body in [world.a,world.b]:
		var shift: Vector3 = -body.forward*0.92-body.center
		body.center += shift
		body.front += shift
		body.rear += shift
		body.w.initialized = false
	var defend := Command.new()
	var attack := Command.new()
	defend.aim = Vector2(0.22,1.02)
	defend.hand = Vector2(-0.12,0.14)
	attack.aim = Vector2(0.04,1.18)
	var result := {"touch":-1,"contact":-1,"guard":false,"tip":Vector3.ZERO}
	for i in range(-180,165):
		defend.tick = i+180
		attack.tick = defend.tick
		if i==0: attack.extension = 1
		if i==sweep_tick:
			defend.aim = Vector2(-0.55,1.02)
			defend.hand.x = -0.30
		if i==85: attack.extension = 0
		world.step(defend,attack)
		if world.collision.guard_hit: result.guard = true
		if world.collision.normal_force>0 and result.contact==-1: result.contact = i
		if world.hits[1]>=0 and result.touch==-1: result.touch = i
		if i==68: result.tip = world.b.w.tip()
	return result

func run(test: Callable) -> void:
	var open := exchange(999)
	var timely := exchange(40)
	var late := exchange(85)
	print("Thrust ",open," | parried ",timely," | late ",late)
	test.call(open.touch>0 and open.contact==-1,"unopposed extension scores")
	test.call(timely.contact>0 and timely.contact<open.touch and not timely.guard,"blade alone intercepts thrust")
	test.call(timely.tip.x<open.tip.x-0.10 and timely.touch==-1,"displaced point misses through retraction")
	test.call(late.touch==open.touch and late.contact>late.touch,"late parry cannot cancel a touch")
