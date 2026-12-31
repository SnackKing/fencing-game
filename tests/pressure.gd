extends RefCounted
const World = preload("res://simulation/world.gd")
const Command = preload("res://controllers/command.gd")

func run(test: Callable) -> void:
	low_hit(test)
	for hand in [-1,1]:
		for enemy in [-1,1]:
			for french in [true,false]:
				for attack in ["walk","bounce","thrust","lunge","fleche"]:
					press(test,World.new(2,hand,french,enemy),attack)

# Continue to command an advance after the touch. Check the actual curve
# against the torso, independently of the point used by the scoring switch.
func press(test: Callable,world: World,attack: String) -> void:
	var a := world.a
	var w := a.w
	var label := "%s (%d vs %d, French %s)"%[attack,a.hand,world.b.hand,w.french]
	var c := Command.new()
	c.aim.y = 1.24 # Keep both thrusts on the torso line.
	var error := 0.0
	var clearance := INF
	var stop := Vector3.ZERO
	var max_load := 0.0
	for i in 560:
		c.tick = i
		if i==120 and attack not in ["walk","bounce"]: c.extension = 1
		c.lunge = i==140 and attack=="lunge"
		c.fleche = i==140 and attack=="fleche"
		c.fleche_held = i>=140 and attack=="fleche"
		if i==250:
			c.move.y = 1
			c.bounce = attack=="bounce"
		world.step(c,world.drills.step(World.DT))
		if i==430: stop = a.center
		if world.drills.hits[0]==0: continue
		error = maxf(error,w.points[0].distance_to(w.guard))
		var torso: Array = world.b.targets[6]
		for j in w.beam.n:
			var p := w.points[j+1]
			var nearest := Geometry3D.get_closest_point_to_segment(p,torso[0],torso[1])
			clearance = minf(clearance,p.distance_to(nearest)-torso[2])
			error = maxf(error,absf(p.distance_to(w.points[j])-w.cfg.blade_length/w.beam.n))
		max_load = maxf(max_load,w.load_contact.shortening)
	test.call(world.drills.hits[0]==1,"one activation under sustained pressure "+label)
	test.call(clearance>=w.cfg.tip_radius-0.0001 and error<0.000001,"surface and span lengths "+label)
	test.call(a.stopped and w.load_contact.sag>0.10 and absf(max_load-w.cfg.max_shortening)<0.0001,
			"blade bows up to stop "+label)
	test.call(stop.distance_to(a.center)<0.002,"holding forward cannot creep past stop "+label)
	c.bounce = false
	c.move.y = 0 if attack=="thrust" else -1
	c.extension = 0
	for i in 160:
		c.tick += 1
		world.step(c,world.drills.step(World.DT))
	test.call(not a.stopped and w.load_contact.part<0 and not w.button.latched,
			"withdrawal releases point "+label)
	if attack=="thrust":
		c.extension = 1
		for i in 180:
			c.tick += 1
			world.step(c,world.drills.step(World.DT))
		test.call(world.drills.hits[0]==2,"new thrust can score after release "+label)
	else:
		test.call(a.center.z>stop.z+0.10,"retreat from stop "+label)

# A glancing thrust near the hip used to bend upward through the jacket.
func low_hit(test: Callable) -> void:
	var world := World.new(2,-1)
	var c := Command.new()
	c.aim = Vector2(-0.1,0.60)
	var w := world.a.w
	var clearance := INF
	for i in 440:
		c.tick = i
		if i==120: c.extension = 1
		if i==250: c.move.y = 1
		world.step(c,world.drills.step(World.DT))
		if not world.drills.hits[0]: continue
		var torso: Array = world.b.targets[6]
		for p in w.points:
			var nearest := Geometry3D.get_closest_point_to_segment(p,torso[0],torso[1])
			clearance = minf(clearance,p.distance_to(nearest)-torso[2])
	test.call(clearance>0 and world.drills.hits[0]==1 and world.a.stopped,"oblique bow clears hip")
	c.move.y = 0
	world.step(c,world.drills.step(World.DT),false)
	test.call(w.load_contact.blocked and world.hits[0]<0,"Halt preserves support without scoring")
