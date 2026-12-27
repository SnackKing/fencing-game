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
	for swap in [false,true]:
		check_push(test,swap)
		for direction in [Vector2.UP,Vector2.LEFT,Vector2.RIGHT]:
			check_boundary(test,swap,direction)
	check_close(test)

func check_push(test: Callable,swap: bool) -> void:
	var w := World.new(World.Drills.SPARRING,-1.,false,-1.)
	var holder := w.b if swap else w.a
	var start := holder.center
	var stationary := Command.new()
	stationary.aim = Vector2(0,1.22)
	stationary.extension = 1.
	var closing := Command.new()
	closing.aim = Vector2(-.73,.7)
	closing.move.y = 1.
	for i in 1200:
		stationary.tick = i
		closing.tick = i
		if swap: w.step(closing,stationary)
		else: w.step(stationary,closing)
	test.call(w.drills.halt_reason=="Blade pressure" and holder.w.load_contact.shortening>.14
			and w.drills.hits[int(swap)]==1,"a supported point takes a touch before the sparring break")
	test.call(holder.center.is_equal_approx(start) and not holder.stopped,
			"continued pressure cannot drive a stationary fencer backwards")

func check_boundary(test: Callable,swap: bool,direction: Vector2) -> void:
	var w := World.new(World.Drills.SPARRING)
	var move := Command.new()
	move.move = direction
	var wait := Command.new()
	for i in 1800:
		if swap: w.step(wait,move)
		else: w.step(move,wait)
		if w.drills.halt_reason: break
	var body := w.b if swap else w.a
	var inside := true
	for foot in [body.front,body.rear]:
		if absf(foot.x)>.75 or absf(foot.z)>7.: inside = false
	test.call(inside and w.drills.halt_reason=="Strip boundary","sparring stops inside each side and end")

func check_close(test: Callable) -> void:
	var w := World.new(World.Drills.SPARRING)
	var rush := Command.new()
	rush.move.y = 1.
	rush.aim = Vector2(.96,1.02)
	for i in 600:
		w.step(rush,rush)
		if w.drills.halt_reason: break
	test.call(w.drills.halt_reason=="Close quarters" and w.a.center.z>w.b.center.z,
			"sparring breaks before the bodies pass with both points wide")
