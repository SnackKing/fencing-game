extends RefCounted
const World = preload("res://simulation/world.gd")
const Command = preload("res://controllers/command.gd")
const Human = preload("res://input/human.gd")
const Controls = preload("res://tests/controls.gd")

# Identical incoming thrust, changing only the timing of the defender's hand
# and point sweep. Use real body capsules, spring closure and weapon dynamics.
func exchange(sweep_tick: int,withdraw_tick := 90) -> Dictionary:
	var world := World.new()
	for body in [world.a,world.b]:
		var shift: Vector3 = -body.forward*0.92-body.center
		body.center += shift
		body.front += shift
		body.rear += shift
		body.w.initialized = false
	var defend := Command.new()
	var attack := Command.new()
	# Short arms at close distance, with the defender's bell above the attack.
	defend.extension = .25
	attack.extension = .25
	defend.aim = Vector2(0.22,1.02)
	defend.hand = Vector2(-0.12,0.21)
	attack.hand.y = .05
	attack.aim = Vector2(0.04,1.18)
	var result := {"touch":-1,"contact":-1,"guard":false,"tip":Vector3.ZERO}
	for i in range(-180,165):
		defend.tick = i+180
		attack.tick = defend.tick
		if i==0: attack.extension = 1
		if i==sweep_tick:
			defend.aim = Vector2(-0.55,1.02)
			defend.hand.x = -0.30
		if i==withdraw_tick: attack.extension = 0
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
	for tick in [28,32,46]:
		var caught := exchange(tick)
		test.call(caught.contact>0 and caught.contact<open.touch and caught.touch==-1 and not caught.guard,
				"an earlier or later blade sweep can hold the line through withdrawal")
	var graze := exchange(32,85)
	test.call(graze.contact>0 and graze.touch>85 and not graze.guard,
			"earlier withdrawal can still graze the target after blade contact")
	for hand in [-1.,1.]:
		for french in [false,true]:
			free_sweep(test,hand,french)
			var still := drill(hand,french,999)
			test.call(still.touch_received and still.blade_distance<0,"attack drill reaches a stationary defender")
			for tick in [290,310]:
				var sweep := drill(hand,french,tick)
				test.call(sweep.blade_distance>0 and sweep.blade_distance<.45 and not sweep.touch_received
						and sweep.hits[1]==0,"manual inside sweep intercepts with the near half of the blade")
	var missed := drill(1.,false,350)
	test.call(missed.touch_received and missed.blade_distance<0,"ignore contact after the touch")
	var hand_only := drill(1.,false,300,false)
	test.call(hand_only.touch_received,"hand alone leaves the point in line in this exercise")

# Move the mouse at 60 Hz for 0.10 s, without an opponent masking overshoot.
func free_sweep(test: Callable,hand: float,french: bool) -> void:
	var body := World.Athlete.new(1.,hand,french)
	var human := Human.new()
	human.link_hand = true
	var motion := InputEventMouseMotion.new()
	for i in 280: body.step(human.sample(i,body.w.extension),World.DT)
	var start := body.w.tip().x
	var farthest := 0.
	var peak := 0.
	human.event(Controls.key(KEY_SHIFT))
	motion.screen_relative = Vector2(-hand*215/6.,0)
	for i in 285:
		if i<24 and i%4==0: human.event(motion)
		if i==24: human.event(Controls.key(KEY_SHIFT,false))
		body.step(human.sample(280+i,body.w.extension),World.DT)
		farthest = maxf(farthest,hand*(start-body.w.tip().x))
		peak = maxf(peak,body.w.tip().distance_to(body.w.old[-1])/World.DT)
	var reach := hand*(start-body.w.tip().x)
	print("Sweep hand ",hand," French ",french," peak m/s ",peak," reach m ",reach," overshoot m ",farthest-reach)
	test.call(peak<5.0 and reach>.49 and farthest-reach<.07,"controlled sweep still covers the line")

# Identical mouse events go through the normal human control path. The
# partner extends on a fixed line and has no access to the defender's input.
func drill(hand: float,french: bool,at: int,linked := true) -> World.Drills:
	var world := World.new(World.Drills.ATTACK,hand,french,-hand,true)
	var human := Human.new()
	human.link_hand = not linked
	var button := MOUSE_BUTTON_LEFT if linked else MOUSE_BUTTON_RIGHT
	var motion := InputEventMouseMotion.new()
	motion.screen_relative = Vector2(-hand*215/24.,0)
	for i in 600:
		if i==at:
			human.event(Controls.key(KEY_SHIFT))
			human.event(Controls.mouse(button))
		if i>=at and i<at+24: human.event(motion)
		if i==at+24: human.event(Controls.key(KEY_SHIFT,false))
		if i==at+48: human.event(Controls.mouse(button,false))
		world.step(human.sample(i,world.a.w.extension),world.drills.step(World.DT))
	return world.drills
