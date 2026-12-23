extends RefCounted
const World = preload("res://simulation/world.gd")
const Command = preload("res://controllers/command.gd")
const Director = preload("res://referee/director.gd")
const Review = preload("res://replay/touch_replay.gd")
const Contact = preload("res://audio/blade_contact.gd")

func run(test: Callable) -> void:
	var clip := Review.new()
	var cue := Contact.Impact.new()
	cue.key = "steel"
	for at_limit in [false,true]:
		clip.reset()
		# Borrow the practice starting distance, then allow both switches to score.
		var world := World.new(2)
		world.drills = null
		var ref := Director.new()
		if at_limit: ref.rules.score = [14,14]
		ref.enter("Fence",.5,"Allez !")
		var a := Command.new()
		var b := Command.new()
		a.aim = Vector2(0.,1.03)
		b.aim = Vector2(0.,1.32)
		var tips := [Vector3.ZERO,Vector3.ZERO]
		for i in 440:
			a.tick = i
			b.tick = i
			if i==270:
				a.extension = 1.
				b.extension = 1.
			ref.step(world,a,b)
			if world.hits[0]>=0: tips[0] = world.a.w.tip()
			if world.hits[1]>=0: tips[1] = world.b.w.tip()
			clip.capture(world,ref.rules.lights,ref.rules.score,cue if world.tick==312 else null)
			if ref.phase=="Halt": break
		test.call(clip.begin(world,ref.rules.lights,ref.rules.score),"physical double reaches replay")
		if not clip.playing or not clip.touches[0] or not clip.touches[1]:
			test.call(false,"both physical switch closures captured")
			return
		test.call(clip.awarded!=at_limit,"double at 14 all receives no point")
		test.call(clip.first_tick==clip.touches[1].tick-Review.PRE_ROLL and clip.first_tick>1,
				"circular buffer keeps the lead-up to the earlier touch")
		test.call(clip.last_tick==clip.touches[0].tick and clip.touches[1].tick<clip.last_tick,
				"stop on the later hit, before the decision")
		test.call(not clip.landed(0) and not clip.landed(1),"both masks dark during replay lead-in")
		for side in 2:
			var hit := clip.touches[side]
			test.call(hit.region=="Torso" and hit.point.is_equal_approx(tips[side]),
					"body region and position at scoring switch closure")
			test.call(clip.blade_at(side,hit.tick)[-1].is_equal_approx(tips[side]),"captured blade survives withdrawal")
		var events := []
		for i in Review.PRE_ROLL-Review.SLOW_TICKS: clip.advance(World.DT)
		test.call(clip.tick==clip.slow_tick and clip.speed==.25,"slow motion begins 250 ms before contact")
		for i in 4: clip.advance(World.DT)
		test.call(clip.tick==clip.slow_tick+1,"quarter speed advances one sample in four ticks")
		var saw_first := false
		for i in 340:
			var sound := clip.advance(World.DT)
			if sound: events.append(sound)
			if clip.tick==clip.touches[1].tick: saw_first = clip.landed(1) and not clip.landed(0)
		test.call(saw_first and clip.landed(0) and clip.landed(1),"each mask lights at its own hit, including 14 all")
		test.call(events==[cue],"play each recorded blade impact once even in slow motion")
		clip.pose()
		test.call(clip.tick==clip.last_tick and clip.hold>0. and clip.a.w.tip().is_equal_approx(tips[0]),
				"held final frame contains the actual scored point")
		clip.reset()
		test.call(not clip.begin(world,ref.rules.lights,ref.rules.score),"stale lights cannot trigger another replay")
	clip.reset()
	var w := World.new()
	w.hits[1] = 0.
	w.b.w.load_contact.part = 8
	clip.capture(w,[false,true],[0,0])
	test.call(not clip.begin(w,[false,false],[0,0]),"annulled light suppresses replay")
