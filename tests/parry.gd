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
	var late := exchange(52)
	print("Thrust ",open," | parried ",timely," | late ",late)
	test.call(open.touch>0 and open.contact==-1,"unopposed extension scores")
	test.call(timely.contact>0 and timely.contact<open.touch and not timely.guard,"blade alone intercepts thrust")
	test.call(timely.tip.x<open.tip.x-0.10 and timely.touch==-1,"displaced point misses through retraction")
	test.call(late.touch==open.touch and late.guard,"a late sweep still concedes the original touch")
	var late_steel := exchange(100)
	test.call(late_steel.touch==open.touch and late_steel.contact>late_steel.touch and not late_steel.guard,
			"late blade contact alone cannot cancel a touch")
	var late_bell := exchange(85)
	test.call(late_bell.touch==open.touch and late_bell.guard,"a later bell interception cannot undo a touch")
	for tick in [28,32,46]:
		var caught := exchange(tick)
		test.call(caught.contact>0 and caught.contact<open.touch and caught.touch==-1 and not caught.guard,
				"an earlier or later blade sweep can hold the line through withdrawal")
	var held := exchange(32,85)
	test.call(held.contact>0 and held.touch<0 and not held.guard,"pressure holds the blade through early withdrawal")
	var narrow := exchange(26,72)
	test.call(narrow.contact>0 and narrow.touch<0 and not narrow.guard,
			"localized bending keeps the point clear through withdrawal")
	var graze := exchange(24,72)
	test.call(graze.contact>0 and graze.contact<72 and graze.touch>72 and not graze.guard,
			"earlier withdrawal can still graze the target after blade contact")
	for hand in [-1.,1.]:
		for french in [false,true]:
			check_attack_guard(test,hand,french)
			free_sweep(test,hand,french)
			var still := drill(hand,french,999)
			test.call(still.touch_received and still.blade_distance<0,"attack drill reaches a stationary defender")
			for tick in [290,310]:
				var sweep := drill(hand,french,tick)
				test.call(sweep.blade_distance>0 and sweep.blade_distance<.45 and not sweep.touch_received
						and sweep.hits[1]==0,"manual inside sweep intercepts with the near half of the blade")
	var missed := drill(1.,false,390)
	test.call(missed.touch_received and missed.blade_distance<0,"ignore contact after the touch")
	var hand_only := drill(1.,false,300,false)
	test.call(hand_only.touch_received,"hand alone leaves the point in line in this exercise")
	var bind := drill(1.,false,295,true,160.)
	test.call(not bind.touch_received and bind.blade_time>.6 and bind.last_blade_distance>=0
			and bind.last_blade_distance<bind.blade_distance,"short, controlled sweep takes pressure toward the guard")
	test.call(not bind.blade_loaded,"opponent withdrawal ends pressure")
	for french in [false,true]:
		# At the starting height this shorter sweep catches the foible.
		# Previously the point sprang back onto the torso during the lunge.
		quarte(test,french,295,120.,1.65,0.)
		quarte(test,french,295,215.,1.32,0.)
		quarte(test,french,305,120.,1.65,.70)
		# The point can reach the bell almost end-on during an early sweep.
		quarte(test,french,275,160.,1.50,0.,false)
	# A point resting on the torso can load the bell at the same time.
	quarte(test,true,285,120.,1.50,0.)
	check_feedback(test)

func check_attack_guard(test: Callable,hand: float,french: bool) -> void:
	for enemy in [hand,-hand]:
		var world := World.new(World.Drills.ATTACK,hand,french,enemy)
		var c := Command.new()
		var pose_error := 0.
		var axis_error := 0.
		var initial_contact := false
		var hit := -1
		var point := Vector3.ZERO
		var opening: Vector3 = world.a.joints.shoulder
		var mirror := Vector3(-hand*enemy,1,-1)
		for i in 420:
			c.tick = i
			world.step(c,world.drills.step(World.DT))
			if world.hits[1]>=0. and hit<0:
				hit = world.b.w.load_contact.part
				point = world.b.w.tip()
			if i<240:
				var a := world.a
				var b := world.b
				for key in ["hip","fknee","bknee","elbow","hand","off","mask"]:
					var expected: Vector3 = (a.joints[key]-a.center)*mirror
					pose_error = maxf(pose_error,expected.distance_to(b.joints[key]-b.center))
				axis_error = maxf(axis_error,(a.w.axis*mirror).angle_to(b.w.axis))
				initial_contact = initial_contact or world.collision.normal_force>0 or world.collision.guard_hit
		test.call(pose_error<.0001 and not initial_contact,"same opening guard with clear blades for either partner")
		# Different grip inertias affect the response to natural wrist tremor.
		test.call(axis_error<.001,"opening blade directions match to one milliradian")
		test.call(world.drills.touch_received and world.drills.blade_distance<0.,
				"the selected hand lands an unopposed Attack drill lunge")
		test.call(hit==7 and absf(point.x-opening.x)<.09 and absf(point.y-opening.y)<.09,
				"unopposed extension hits the weapon-side shoulder for either grip and hand")
		if enemy!=hand:
			var mixed := drill(hand,french,295,true,215.,enemy)
			test.call(mixed.blade_distance>0. and not mixed.touch_received,"quarte works against the opposite hand")

# Mirror the full exchange, including the same anatomical forearm rotation.
# Check the bell geometry independently of the impulses reported by the solver.
func quarte(test: Callable,french: bool,at: int,travel: float,height: float,roll: float,expect_hold := true) -> void:
	var tips := PackedVector3Array()
	var label := "French" if french else "pistol"
	for hand in [1.,-1.]:
		var world := World.new(World.Drills.ATTACK,hand,french,hand)
		var h := Human.new()
		var motion := InputEventMouseMotion.new()
		motion.screen_relative = Vector2(0,(h.c.aim.y-height)/.0014)
		h.event(motion)
		h.auto_roll = false # fixed manual rotation for the bell-clearance fixture
		h.c.roll = roll
		motion.screen_relative = Vector2(-hand*travel/6.,0)
		var clearance := INF
		var mirror_error := 0.
		for i in 565:
			if i==at:
				h.event(Controls.key(KEY_SHIFT))
				h.event(Controls.mouse(MOUSE_BUTTON_LEFT))
			if i>=at and i<at+24 and (i-at)%4==0: h.event(motion)
			if i==at+24: h.event(Controls.key(KEY_SHIFT,false))
			if i==at+32: h.event(Controls.mouse(MOUSE_BUTTON_LEFT,false))
			# The bell-clearance regression needs a close inside feed. Keep it
			# independent of the practice coach's weapon-shoulder attack.
			var inside := world.drills.step(World.DT)
			var t := world.drills.time
			inside.aim = Command.GUARD_AIM.lerp(Vector2(.04*hand,1.33),smoothstep(.65,.90,t)*(1.-smoothstep(2.,2.5,t)))
			world.step(h.sample(i,world.a.w.extension),inside)
			var w := world.a.w
			var incoming := world.b.w
			if hand>0:
				tips.append(incoming.tip())
			else:
				mirror_error = maxf(mirror_error,incoming.tip().distance_to(tips[i]*Vector3(-1,1,1)))
			if i<at: continue
			var center := w.guard-w.axis*.032
			for j in incoming.beam.n:
				var p := Geometry3D.get_closest_point_to_segment(center,incoming.points[j],incoming.points[j+1])
				clearance = minf(clearance,p.distance_to(center))
		var d := world.drills
		test.call(d.guard_contact and clearance>=.0679 and clearance<.069,"quarte keeps steel outside the bell "+label)
		if expect_hold:
			test.call(not d.touch_received and d.blade_time>.25,"quarte carries a live attack wide "+label)
		if hand<0: test.call(mirror_error<.0001,"same-hand quarte mirrors the attacking point "+label)

func check_feedback(test: Callable) -> void:
	var world := World.new(World.Drills.ATTACK)
	var drills := world.drills
	var blade := world.collision
	drills.attacking = true
	blade.guard_hit = true
	drills.observe(world.a.w,blade,false,World.DT)
	test.call(drills.guard_contact and drills.blade_time==0. and drills.blade_distance<0,"guard alone adds no blade time")
	blade.guard_hit = false
	blade.normal_force = 5.
	blade.distance_from_guard = .28
	drills.observe(world.a.w,blade,false,World.DT)
	blade.distance_from_guard = .12
	drills.observe(world.a.w,blade,false,World.DT)
	test.call(drills.blade_loaded and drills.blade_distance==.28 and drills.last_blade_distance==.12,
			"practice records the start and latest pressure locations")
	blade.normal_force = 0.
	blade.guard_hit = true
	drills.time += 16*World.DT
	drills.observe(world.a.w,blade,true,World.DT)
	blade.normal_force = 4.
	blade.distance_from_guard = .45
	drills.observe(world.a.w,blade,false,World.DT)
	test.call(not drills.blade_loaded and drills.blade_time==2*World.DT and drills.last_blade_distance==.12,
			"separation and post-touch contact do not add to the result")
	test.call(is_equal_approx(drills.release_to_hit,16*World.DT),"guard contact cannot hide the time since steel separated")
	drills.time = 4.4
	for i in 48: drills.step(World.DT)
	test.call(drills.attacking and not drills.touch_received and drills.blade_time==0. and drills.last_blade_distance<0
			and drills.release_to_hit==0.,
			"next attack clears the old exchange")
	drills.mode = World.Drills.BLADE_WORK
	blade.guard_hit = false
	drills.observe(world.a.w,blade,false,World.DT)
	blade.normal_force = 0.
	for i in 36:
		drills.step(World.DT)
		drills.observe(world.a.w,blade,false,World.DT)
	blade.normal_force = 7.
	blade.distance_from_guard = .31
	drills.observe(world.a.w,blade,false,World.DT)
	test.call(drills.blade_distance==.31 and drills.blade_time==World.DT,"blade work starts a new reading after release")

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
func drill(hand: float,french: bool,at: int,linked := true,travel := 215.,enemy := 0.) -> World.Drills:
	var world := World.new(World.Drills.ATTACK,hand,french,hand if enemy==0. else enemy)
	var human := Human.new()
	human.link_hand = not linked
	var button := MOUSE_BUTTON_LEFT if linked else MOUSE_BUTTON_RIGHT
	var motion := InputEventMouseMotion.new()
	motion.screen_relative = Vector2(-hand*travel/24.,0)
	for i in 600:
		if i==at:
			human.event(Controls.key(KEY_SHIFT))
			human.event(Controls.mouse(button))
		if i>=at and i<at+24: human.event(motion)
		if i==at+24: human.event(Controls.key(KEY_SHIFT,false))
		if i==at+48: human.event(Controls.mouse(button,false))
		world.step(human.sample(i,world.a.w.extension),world.drills.step(World.DT))
	return world.drills
