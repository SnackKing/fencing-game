extends RefCounted
const Contact = preload("res://simulation/collision/blades.gd")
const Weapon = preload("res://simulation/weapons/epee.gd")
const Command = preload("res://controllers/command.gd")
func run(test: Callable) -> void:
	var solver := Contact.new()
	var hit := solver.sweep(Vector3(-1,0.05,0),Vector3(1,0.05,0),Vector3.FORWARD,Vector3.BACK,Vector3(0.04,-0.1,0),Vector3(0.04,-0.1,0),Vector3.ZERO,Vector3.ZERO,0.006)
	test.call(hit and absf(hit.time-0.44)<0.001,"24 m/s sweep")
	test.call(hit and hit.motion.slide(hit.normal).length()>0.03,"tangential sliding")
	var a := Weapon.new()
	var b := Weapon.new(-1,1,true)
	test.call(b.beam.inertia>a.beam.inertia,"grip moment")
	test.call(solver.inverse_mass(a,0.2)<solver.inverse_mass(a,0.9),"forte leverage")
	var c := Command.new()
	for i in 240:
		c.tick = i
		a.step(c,Vector3(0.18,1.4,1.12),0,1.0/240)
		b.step(c,Vector3(-0.18,1.4,-1.12),0,1.0/240)
		solver.solve(a,b,1.0/240)
	test.call(a.tip().is_finite() and b.tip().is_finite(),"paired stability")
	for n in [16,24,32]:
		var half: float = 0.45/n
		var jump := Vector3.DOWN*0.10
		var crossing := solver.sweep(Vector3(-half,0.05,0),Vector3(half,0.05,0),
				Vector3.FORWARD*half,Vector3.BACK*half,jump,jump,Vector3.ZERO,Vector3.ZERO,0.006)
		test.call(crossing and absf(crossing.time-0.44)<0.001,"mid-span sweep at %d spans"%n)
		bind_test(test,n)

# The two curves cross in the YZ projection. Check their X ordering there,
# independently of the solver, even as contact slides between spans.
func lateral_gap(a: Weapon,b: Weapon) -> float:
	for i in a.beam.n:
		var p := a.points[i]
		var u := a.points[i+1]-p
		for j in b.beam.n:
			var v := b.points[j+1]-b.points[j]
			var delta := b.points[j]-p
			var det := u.y*v.z-u.z*v.y
			if absf(det)<1e-9: continue
			var s := (delta.y*v.z-delta.z*v.y)/det
			var t := (delta.y*u.z-delta.z*u.y)/det
			if s>=0 and s<=1 and t>=0 and t<=1:
				return -delta.x+u.x*s-v.x*t
	return -INF

func bind_test(test: Callable,n: int) -> void:
	var a := Weapon.new(1,1,false,n)
	var b := Weapon.new(-1,-1,false,n)
	var solver := Contact.new()
	var c := Command.new()
	var d := Command.new()
	# Set the same short reach for both sides of this bind.
	c.extension = .25
	d.extension = .25
	c.aim = Vector2(0.50,1.55)
	d.aim = Vector2(-0.18,1.55)
	var min_gap := INF
	var history_error := 0.0
	var length_error := 0.0
	var loaded_ticks := 0
	var dt := 1.0/240
	for i in 600:
		if i==360: c.aim.x = 0.04
		var previous := a.tip()
		a.step(c,Vector3(0.18,1.405,1.04),0,dt)
		b.step(d,Vector3(0.18,1.405,-1.04),0,dt)
		if i<360: continue
		solver.solve(a,b,dt)
		history_error = maxf(history_error,a.old[-1].distance_to(previous))
		min_gap = minf(min_gap,lateral_gap(a,b))
		if solver.normal_force>0: loaded_ticks += 1
		for w in [a,b]:
			for k in n:
				length_error = maxf(length_error,absf(w.points[k].distance_to(w.points[k+1])-0.90/n))
	test.call(history_error<1e-6,"previous solved curve retained at %d spans"%n)
	test.call(min_gap>0.006 and loaded_ticks>120,"no pass-through during bind at %d spans"%n)
	test.call(length_error<1e-6,"projection preserves span length at %d spans"%n)
	test.call(a.tip().x>0.11 and b.tip().x<0.13,"both points displaced under pressure at %d spans"%n)
