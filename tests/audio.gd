extends RefCounted
const World = preload("res://simulation/world.gd")
const Contact = preload("res://audio/blade_contact.gd")
const Steel = preload("res://audio/steel.gd")
const Blades = preload("res://simulation/collision/blades.gd")
const Drills = preload("res://practice/drills.gd")
const Human = preload("res://input/human.gd")

class MixerProbe extends "res://audio/mixer.gd":
	var events := []
	func play(key: String,_where: Vector3,_db: float,_pitch := 1.0) -> AudioStreamPlayer3D:
		events.append(key)
		return null

func run(test: Callable) -> void:
	check_mixer(test)
	var bank := Steel.bank()
	for key in ["tap","steel","slide","guard"]:
		var stream: AudioStreamWAV = bank[key]
		var data := stream.data
		var peak := 0
		for i in data.size()/2:
			peak = maxi(peak,absi(data.decode_s16(i*2)))
		test.call(stream.mix_rate==48000 and peak>26000 and peak<32767 and data.decode_s16(data.size()-2)==0,
				"contact sample has signal, headroom and a quiet ending "+key)
		if key!="slide":
			test.call(power(data,.0,.01)>30.*power(data,.085,.095),"short attack and decaying tail "+key)
	var detector := Contact.new()
	var hit := Blades.new()
	hit.normal_force = 22.
	hit.closing_speed = 1.6
	hit.sliding = 3.
	hit.location = Vector3(.2,1.2,-.5)
	var strike := detector.sample(hit,World.DT)
	test.call(strike!=null and strike.key=="steel" and strike.location==hit.location,
			"high slip speed preserves the initial steel strike")
	hit.closing_speed = .03
	var rubs := 0
	var repeats := 0
	for i in 120:
		var event := detector.sample(hit,World.DT)
		if event and event.key=="slide": rubs += 1
		elif event: repeats += 1
	test.call(rubs>0 and repeats==0,"slide during a bind without repeated strikes")
	hit.sliding = 0.
	var silent := true
	for i in 120:
		if detector.sample(hit,World.DT): silent = false
	test.call(silent,"stationary bind stays quiet")
	hit.guard_hit = true
	hit.guard_force = 7.
	hit.guard_location = Vector3(.1,1.1,1.8)
	var guard := detector.sample(hit,World.DT)
	test.call(guard!=null and guard.key=="guard" and guard.location==hit.guard_location,"guard rings at its own position")
	for i in 84:
		if detector.sample(hit,World.DT): silent = false
	test.call(silent,"guard has one attack per contact")
	var fast := sweep(10)
	var slow := sweep(120) # Half a second to settle onto the presented line.
	test.call(fast.size()>=1 and fast[0].key=="steel","physical beat produces a steel strike")
	test.call(slow.size()==1 and slow[0].key=="tap","light touch followed by sustained pressure gives a single tap")
	if fast and slow: test.call(fast[0].db>slow[0].db,"stronger beat is louder")

func check_mixer(test: Callable) -> void:
	var mixer := MixerProbe.new()
	mixer.clips = {"step":true} # Enable event dispatch without a sound device.
	var world := World.new()
	for i in range(1,1441):
		world.tick = i
		world.a.w.drive = 0. if i<=720 else 2.
		mixer.update(world,World.DT)
	test.call(mixer.events.is_empty(),"idle and free arm movement have no timed noise bursts")
	world.a.footfall = true
	world.b.phase = "lunge"
	world.b.elapsed = World.DT
	world.collision.normal_force = 22.
	world.collision.closing_speed = 1.6
	world.hits[0] = 0.
	mixer.update(world,World.DT)
	test.call(mixer.events==["step","lunge","steel","tip","box"],"footwork, blade and scoring cues still play")
	mixer.free()

func power(data: PackedByteArray,start: float,end: float) -> float:
	var total := 0.
	for i in range(roundi(start*Steel.RATE),roundi(end*Steel.RATE)):
		total += pow(data.decode_s16(i*2),2.)
	return total

func sweep(duration: int) -> Array:
	var world := World.new(Drills.BLADE_WORK)
	var detector := Contact.new()
	var h := Human.new()
	var motion := InputEventMouseMotion.new()
	# Lower the point to the presented blade before sweeping sideways.
	motion.screen_relative = Vector2(0,280)
	h.event(motion)
	motion.screen_relative = Vector2(-180./duration,0.)
	var events := []
	for i in range(-200,duration+180):
		if i>=0 and i<duration: h.event(motion)
		world.step(h.sample(world.tick,world.a.w.extension),world.drills.step(World.DT))
		var event := detector.sample(world.collision,World.DT)
		if event: events.append(event)
	return events
