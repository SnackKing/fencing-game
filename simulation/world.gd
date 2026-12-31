extends RefCounted
const Athlete = preload("res://simulation/biomechanics/athlete.gd")
const Command = preload("res://controllers/command.gd")
const Drills = preload("res://practice/drills.gd")
const DT := 1.0/240.0
var a: Athlete
var b: Athlete
var collision := preload("res://simulation/collision/blades.gd").new()
var target_test := preload("res://simulation/collision/body_hit.gd").new()
var drills: Drills
var tick := 0
var hits := [-1.0,-1.0]
var previous := [0.0,0.0]

func _init(mode := -1,hand := 1.0,french := false,enemy := 0.0,grip := false) -> void:
	a = Athlete.new(1,hand,french)
	if enemy==0.: enemy = 1. # Default coach is right-handed for either player.
	if mode==Drills.BLADE_WORK or mode==Drills.ATTACK:
		grip = false
	b = Athlete.new(-1,enemy,grip)
	if mode>=0:
		drills = Drills.new(mode)
		drills.place(a,b)
		if mode in [Drills.ATTACK,Drills.SPARRING]:
			# Rebuild both poses at drill distance before the first frame.
			a.step(Command.new(),DT)
			b.step(Command.new(),DT)
		if mode==2 or mode==Drills.BLADE_WORK:
			b.balance.stationary = true
			# Settle the stationary partner and both arms before first contact.
			# Otherwise opposite hands spawn overlapping before aim settles.
			var neutral := Command.new()
			var pose := drills.step(0)
			for i in 120:
				a.step(neutral,DT)
				b.step(pose,DT)

# Practice has no referee to walk the fencers out of a halted exchange.
# Finish only an in-flight attack, without accepting inputs or new touches.
func finish_drill_motion() -> void:
	for body in [a,b]:
		if not body.sprinting and not body.recovering_run: continue
		if drills.halt_reason:
			if body.sprinting or body.phase=="brake": body.limit_advance(0.)
		else: body.stop_attack()
		var relax := Command.new()
		relax.aim = body.w.last_aim
		relax.extension = minf(body.w.extension,Command.GUARD_EXTENSION)
		body.step(relax,DT)
		if drills.mode>=2 and body.w.load_contact.part>=0:
			target_test.sample(body,b if body==a else a,DT)

func step(c: Command,d: Command,active := true) -> void:
	if drills and drills.halt_reason:
		finish_drill_motion()
		return
	tick += 1
	hits = [-1.0,-1.0]
	previous = [a.center.z,b.center.z]
	a.step(c,DT)
	if drills and drills.mode<2:
		if drills.target.step(a.w,DT): hits[0] = 0.0
	else:
		b.step(d,DT)
		if active:
			collision.solve(a.w,b.w,DT)
			hits[0] = target_test.sample(a,b,DT)
			if not drills or drills.mode>=3: hits[1] = target_test.sample(b,a,DT)
		else:
			# Keep existing contacts physical through Halte and withdrawal.
			if a.w.load_contact.part>=0: target_test.sample(a,b,DT)
			if b.w.load_contact.part>=0: target_test.sample(b,a,DT)
	# A committed run must plant on body contact, including the follow-through
	# after a light. Never transfer the runner's remaining travel to the rival.
	if (not drills or drills.mode>=2) and a.joints.chest.distance_to(b.joints.chest)<.345:
		for body in [a,b]:
			if body.sprinting or body.phase=="brake":
				if drills: drills.halt_reason = "Close quarters"
				body.limit_advance(0.)
	if hits[0]>=0 or hits[1]>=0:
		a.stop_attack()
		b.stop_attack()
	if drills:
		for body in [a,b]:
			if not body.sprinting: continue
			for foot in [body.front,body.rear]:
				if absf(foot.x)>=.75-Drills.EDGE_MARGIN or absf(foot.z)>=7.-Drills.EDGE_MARGIN:
					body.stop_attack()
			if drills.mode>=2 and a.center.z<b.center.z-.28: body.stop_attack()
		if drills.mode==Drills.SPARRING: drills.check_spacing(a,b)
		drills.observe(a.w,collision,hits[1]>=0,DT)
		for i in 2:
			if hits[i]>=0:
				drills.hits[i] += 1
				drills.last = drills.time
