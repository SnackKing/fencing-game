extends RefCounted
const World = preload("res://simulation/world.gd")
const Command = preload("res://controllers/command.gd")
const WeaponView = preload("res://rendering/weapon_view.gd")

func run(test: Callable) -> void:
	low_hit(test)
	elastica_shape(test)
	for hand in [-1,1]:
		for enemy in [-1,1]:
			for french in [true,false]:
				for attack in ["walk","bounce","thrust","lunge","fleche"]:
					press(test,World.new(2,hand,french,enemy),attack)

# Verify the tapered FIE elastica avoids S-curves/tip hooks and keeps the bell socket coaxial.
func elastica_shape(test: Callable) -> void:
	var world := World.new(2,1,false,1)
	var a := world.a
	var w := a.w
	var c := Command.new()
	c.aim.y = 1.24
	var inflections_deep := 0
	var tip_hook := false
	var peak_foible_turn := 0.0
	var peak_forte_turn := 0.0
	var anchor_miss := 0.0
	for i in 480:
		c.tick = i
		if i==120: c.extension = 1
		if i==250: c.move.y = 1
		world.step(c,world.drills.step(World.DT))
		var lc := w.load_contact
		if lc.part<0 or lc.shortening<0.052: continue
		anchor_miss = maxf(anchor_miss,w.tip().distance_to(lc.anchor))
		var chord := (lc.anchor-w.guard).normalized()
		var plane := lc.plane.slide(chord).normalized()
		var prev_turn := 0.0
		var n := w.beam.n
		var forte_turn := 0.0
		var foible_turn := 0.0
		for j in range(1,n):
			var t0 := (w.points[j]-w.points[j-1]).normalized()
			var t1 := (w.points[j+1]-w.points[j]).normalized()
			var a0 := atan2(t0.dot(plane),t0.dot(chord))
			var a1 := atan2(t1.dot(plane),t1.dot(chord))
			var turn := a1-a0
			if absf(turn)>1e-5:
				if prev_turn!=0.0 and signf(turn)!=signf(prev_turn): inflections_deep += 1
				prev_turn = turn
			if j<n/3: forte_turn += absf(turn)
			elif j>=2*n/3: foible_turn += absf(turn)
		var tip_tangent := (w.points[n]-w.points[n-1]).normalized()
		var tip_angle := absf(atan2(tip_tangent.dot(plane),tip_tangent.dot(chord)))
		if tip_angle<deg_to_rad(15.0): tip_hook = true
		peak_forte_turn = maxf(peak_forte_turn,forte_turn)
		peak_foible_turn = maxf(peak_foible_turn,foible_turn)
	test.call(inflections_deep==0 and not tip_hook and anchor_miss<0.000001,
			"tapered elastica stays single-curved without a tip hook")
	test.call(peak_foible_turn>peak_forte_turn*2.0,
			"foible bends more than twice as much as the stiff forte")
	var view := WeaponView.new()
	view.update(w,a.joints.elbow)
	var forte_dir := (w.points[1]-w.points[0]).normalized()
	test.call((-view.bowl.basis.z).angle_to(forte_dir)<0.001,
			"bell guard and socket align coaxially with the forte root")
	view.free()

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
