extends RefCounted
const World = preload("res://simulation/world.gd")
const Human = preload("res://input/human.gd")
const Controls = preload("res://tests/controls.gd")
const Drills = preload("res://practice/drills.gd")

func run(test: Callable) -> void:
	for hand in [-1,1]:
		for french in [false,true]:
			var label := "hand %d, French %s"%[hand,french]
			var quick := beat(hand,french,10)
			var slow := beat(hand,french,100)
			test.call(not quick.guard and quick.initial==0 and quick.hits==0,"steel alone in beat "+label)
			test.call(quick.force>2*slow.force and quick.deflection>0.05 and quick.deflection>slow.deflection,
					"faster sweep displaces the other point farther "+label)
			var snap := flick(hand,french,12)
			var lower := flick(hand,french,100)
			var independent := flick(hand,french,12,false)
			test.call(independent.arm and not independent.screened and independent.hits==1,"hand-only flick "+label)
			test.call(snap.arm and not snap.screened and snap.hits==1,"flick over guard to forearm "+label)
			test.call(snap.tip>0.2 and snap.hilt<0 and lower.hits==0,"bent tip direction and speed matter "+label)
			# A longer stroke should also whip over the bell when 60 Hz
			# mouse reports arrive in chunks between physics ticks.
			for ticks in [12,16,20]:
				var sweep := flick(hand,french,ticks,false,250.,4)
				test.call(sweep.arm and sweep.hits==1 and not sweep.screened,"60 Hz flick over guard "+label+" / "+str(ticks))
			print(label," beat N ",snappedf(quick.force,0.1)," displacement m ",snappedf(quick.deflection,0.001),
					" flick tick ",snap.tick," speed m/s ",snappedf(snap.speed,0.1))

func beat(hand: int,french: bool,duration: int) -> Dictionary:
	var world := World.new(Drills.BLADE_WORK,hand,french,hand)
	var h := Human.new()
	var motion := InputEventMouseMotion.new()
	# Lower the point to the presented blade before sweeping sideways.
	motion.screen_relative = Vector2(0,280)
	h.event(motion)
	motion.screen_relative = Vector2(-180.0*hand/duration,0)
	var start_x := 0.0
	var result := {"guard":false,"initial":0.0,"force":0.0,"deflection":0.0,"hits":0}
	for i in range(-200,130):
		if i>=0 and i<duration: h.event(motion)
		world.step(h.sample(world.tick,world.a.w.extension),world.drills.step(World.DT))
		if i<=0:
			result.initial = maxf(result.initial,world.collision.normal_force)
			start_x = world.b.w.tip().x
		else:
			if world.collision.guard_hit: result.guard = true
			result.force = maxf(result.force,world.drills.peak_force)
			result.deflection = maxf(result.deflection,absf(world.b.w.tip().x-start_x))
	result.hits = world.drills.hits[0]+world.drills.hits[1]
	return result

# Same setup for both trials. Aim above the forearm, raise the hand, take
# a short step, extend, then lower the mouse the same distance at two rates.
func flick(hand: int,french: bool,duration: int,linked := true, travel := 0.,interval := 1) -> Dictionary:
	var world := World.new(Drills.BLADE_WORK,hand,french,hand)
	var h := Human.new()
	h.link_hand = linked
	var motion := InputEventMouseMotion.new()
	var w := world.a.w
	var result := {"arm":false,"screened":false,"hits":0,"tip":0.0,"hilt":0.0,"tick":-1,"speed":0.0}
	for i in range(-440,112):
		match i:
			-440:
				# The linked hand lift supplies the same 0.46 m point rise.
				motion.screen_relative = Vector2(-0.23*hand,0.41 if linked else -0.05)/0.0014
				h.event(motion)
			-360:
				h.event(Controls.key(KEY_SHIFT))
				var sensitivity := h.sweep_sensitivity if linked else h.sensitivity
				motion.screen_relative = Vector2(0,-0.23/(0.0014*sensitivity))
				h.event(motion)
				h.event(Controls.key(KEY_SHIFT,false))
			-300:
				h.event(Controls.key(KEY_X))
				h.event(Controls.key(KEY_W))
			-290:
				h.event(Controls.key(KEY_W,false))
				h.event(Controls.key(KEY_X,false))
			-220:
				var extend := InputEventMouseButton.new()
				extend.button_index = MOUSE_BUTTON_LEFT
				extend.pressed = true
				h.event(extend)
		if i>=0 and i<duration and i%interval==0:
			var pixels := travel if travel>0. else (200.0 if french else 190.0)
			motion.screen_relative = Vector2(0,pixels*mini(interval,duration-i)/duration)
			h.event(motion)
		world.step(h.sample(world.tick,w.extension),world.drills.step(World.DT))
		if i>=0 and (world.collision.guard_hit or world.collision.normal_force>0): result.screened = true
		if world.hits[0]>=0:
			result.hits += 1
			result.tick = i
			result.arm = w.load_contact.part==10
			result.tip = -w.free_tangent.dot(w.load_contact.normal)
			result.hilt = -w.axis.dot(w.load_contact.normal)
			result.speed = world.drills.peak_speed
	return result
