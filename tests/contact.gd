extends RefCounted
const Contact = preload("res://simulation/collision/blades.gd")
const Weapon = preload("res://simulation/weapons/epee.gd")
const Command = preload("res://controllers/command.gd")
const World = preload("res://simulation/world.gd")
const Opponent = preload("res://ai/opponent.gd")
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
	forte_opposition(test,false)
	forte_opposition(test,true)
	opponent_release(test)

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
	var steady_ticks := 0
	var steady_peak := 0.
	var dt := 1.0/240
	for i in 600:
		c.tick = i
		d.tick = i
		if i==360: c.aim.x = 0.04
		var previous := a.tip()
		a.step(c,Vector3(0.18,1.405,1.04),0,dt)
		b.step(d,Vector3(0.18,1.405,-1.04),0,dt)
		if i<360: continue
		solver.solve(a,b,dt)
		history_error = maxf(history_error,a.old[-1].distance_to(previous))
		min_gap = minf(min_gap,lateral_gap(a,b))
		if solver.normal_force>0: loaded_ticks += 1
		if i>=480:
			if solver.normal_force>0: steady_ticks += 1
			steady_peak = maxf(steady_peak,solver.normal_force)
		for w in [a,b]:
			for k in n:
				length_error = maxf(length_error,absf(w.points[k].distance_to(w.points[k+1])-0.90/n))
	test.call(history_error<1e-6,"previous solved curve retained at %d spans"%n)
	test.call(min_gap>0.006 and loaded_ticks>120,"no pass-through during bind at %d spans"%n)
	test.call(length_error<1e-6,"projection preserves span length at %d spans"%n)
	test.call(a.tip().x>0.11 and b.tip().x<0.13,"both points displaced under pressure at %d spans"%n)
	test.call(steady_ticks==120 and steady_peak<4.,"steady half-second of pressure without repeated impacts at %d spans"%n)

	# Keep A pressing. B lowers the point, passes underneath and lifts on
	# the opposite side. No release command or contact timer is involved.
	var clear_under := false
	var last_force := -1
	for i in range(600,876):
		c.tick = i
		d.tick = i
		if i==600: d.aim.y = .75
		if i==660: d.aim.x = -.6
		if i==730: d.aim.y = 1.55
		a.step(c,Vector3(.18,1.405,1.04),0,dt)
		b.step(d,Vector3(.18,1.405,-1.04),0,dt)
		solver.solve(a,b,dt)
		if solver.normal_force>0: last_force = i
		if i==648: clear_under = b.tip().y<a.tip().y-.35 and lateral_gap(a,b)==-INF
	var exit_gap := lateral_gap(a,b)
	test.call(clear_under and last_force<624 and is_finite(exit_gap) and exit_gap<-.1,
			"the pressured blade can disengage underneath and change lines at %d spans"%n)

# A holds the same command while B extends into A's forte. Compare both
# points to the same motions in free space, then let B leave by either route.
func forte_opposition(test: Callable,withdraw: bool) -> void:
	var a := Weapon.new()
	var b := Weapon.new(-1,-1)
	var free_a := Weapon.new()
	var free_b := Weapon.new(-1,-1)
	var solver := Contact.new()
	var c := Command.new()
	var d := Command.new()
	c.extension = .25
	d.extension = .25
	c.aim = Vector2(.50,1.62)
	d.aim = Vector2(-.18,1.32)
	var held := 0
	var own := 0.
	var other := INF
	var last := -1
	var under := false
	for i in 715:
		c.tick = i
		d.tick = i
		if i==180: c.aim.x = -.24
		if i==290: d.extension = .82
		if i==480:
			if withdraw: d.extension = 0.
			else: d.aim.y = .75
		if not withdraw:
			if i==536: d.aim.x = -.60
			if i==590: d.aim.y = 1.32
		for w in [a,free_a]: w.step(c,Vector3(.18,1.405,.89),0,World.DT)
		for w in [b,free_b]: w.step(d,Vector3(.18,1.405,-.89),0,World.DT)
		solver.solve(a,b,World.DT)
		if solver.normal_force>0: last = i
		if i>=360 and i<480:
			if last==i and solver.distance_from_guard<.20 and solver.location.distance_to(b.guard)>.50:
				held += 1
			own = maxf(own,absf(a.tip().x-free_a.tip().x))
			other = minf(other,free_b.tip().x-b.tip().x)
		if i==528: under = lateral_gap(a,b)==-INF and b.tip().y<a.tip().y-.35
	if withdraw:
		test.call(last>=480 and last<600 and b.tip().distance_to(free_b.tip())<.005,
				"withdrawing along the forte frees the blade and restores the wrist")
	else:
		test.call(held==120 and other>.09 and other>5.*own,
				"forte holds the extending foible wide for a full half-second")
		var gap := lateral_gap(a,b)
		test.call(under and last<504 and is_finite(gap) and gap<-.05,
				"the same forte hold allows a disengagement without lifting pressure")

# Start free sparring at close measure and let a seeded opponent decide how
# to leave the engagement. Both athletes still consume ordinary commands.
func opponent_release(test: Callable) -> void:
	var world := World.new(4,1,false,-1,false)
	var a := world.a
	var b := world.b
	for body in [a,b]:
		var shift: Vector3 = -body.forward*1.123-body.center
		body.center += shift
		body.front += shift
		body.rear += shift
		body.w.initialized = false
	var bot := Opponent.new(5,2,false)
	var c := Command.new()
	c.extension = .25
	c.aim = Vector2(.50,1.55)
	bot.c.extension = .25
	bot.c.aim = Vector2(-.18,1.55)
	bot.next = 428
	var started := -1
	var last_contact := -1
	var below := false
	var crossed := false
	for i in 700:
		c.tick = i
		bot.c.tick = i
		if i==240: c.aim.x = .04
		if i>=360:
			bot.sample(i,b,a,0,180.)
			if started<0 and bot.objective=="Disengage": started = i
		world.step(c,bot.c)
		if i<240: continue
		if world.collision.normal_force>0: last_contact = i
		if started<0: continue
		var gap := lateral_gap(a.w,b.w)
		if gap==-INF and b.w.tip().y<a.w.tip().y-.3: below = true
		if below and is_finite(gap) and gap<-.05:
			crossed = true
			break
	test.call(started>=360+bot.delay and last_contact>=started and crossed,
			"delayed opponent can free a loaded blade by changing lines")
	bot.begin_exchange()
	test.call(bot.pressure_samples==0 and bot.escape_until==0 and bot.history.is_empty(),
			"no stale blade pressure after a restart")
