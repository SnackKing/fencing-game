extends RefCounted
const World = preload("res://simulation/world.gd")
const Command = preload("res://controllers/command.gd")
func run(test: Callable) -> void:
	for id in World.Drills.NAMES.size():
		var world := World.new(id)
		var c := Command.new()
		if id in [0,2]: c.aim.y = 1.24
		for i in 400:
			c.tick = i
			if i==100: c.extension = 1
			if id==2 and i==100: c.lunge = true
			world.step(c,world.drills.step(World.DT))
			c.lunge = false
		test.call(world.a.w.tip().is_finite(),"drill %d"%id)
		if id==0 or id==2:
			print("Drill ",id," hits ",world.drills.hits)
			test.call(world.drills.hits[0]>0,"physical drill %d"%id)
