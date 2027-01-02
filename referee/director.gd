extends RefCounted
const World = preload("res://simulation/world.gd")
const Command = preload("res://controllers/command.gd")
const Rules = preload("res://rules/bout.gd")
var rules: Rules
var singles := [0,0]
var doubles := 0
var targets := [-1,-1]
var phase := "Salute"
var subtitle := "Salut"
var wait := 1.1
var goals := [Vector3.ZERO,Vector3.ZERO]
var no_score := false
var reason := ""
var skip := false
var sequence := 0
var elapsed_us := 0
var fence_ticks := 0
var cutoff := [false,false]

func _init(seed_value := 1) -> void:
	rules = Rules.new(seed_value)

func enter(next: String,duration: float,text: String) -> void:
	phase = next
	wait = duration
	subtitle = text
	sequence += 1

func positions(world: World,reset: bool,exit_side := -1) -> void:
	var z: float = world.a.center.z
	var other: float = world.b.center.z
	if exit_side==0: z = maxf(z,world.a.origin.z)+1
	if exit_side==1: other = minf(other,world.b.origin.z)-1
	if exit_side>=0 and (z>7.40 or other< -7.40):
		rules.award(exit_side==1,exit_side==0)
		reset = true
	var mid := clampf((z+other)/2,-4.98,4.98)
	var gap := maxf(1.7,(z-other)*0.5)
	goals[0] = Vector3(0,0,2.41 if reset else minf(6.99,mid+gap))
	goals[1] = Vector3(0,0,-2.41 if reset else maxf(-6.99,mid-gap))

func halt(world: World,why: String,reset := true,exit_side := -1) -> void:
	reason = why
	world.a.stop_attack()
	world.b.stop_attack()
	world.a.clear_requests()
	world.b.clear_requests()
	positions(world,reset,exit_side)
	enter("Halt",0.65,"Halte !")

func automatic(body,index: int) -> Command:
	var c := Command.new()
	if phase in ["Salute","Final salute"]: c.aim.y = 1.94
	elif body.w.load_contact.part>=0: c.aim = body.w.last_aim
	else: c.aim.y = 0.65
	c.extension = 0.03
	if body.phase=="lunged": c.move.y = -1
	if phase=="Walk" and body.phase=="ready":
		var v: Vector3 = goals[index]-body.center
		if v.length()>0.002:
			c.length = minf(v.length(),0.44)
			c.move = Vector2(v.x,-v.z).normalized()*body.side
			c.explosive = true
	return c

func step(world: World,c: Command,d: Command) -> void:
	if phase=="Finished": return
	var dt := World.DT
	if phase=="Ready" and (c.initiated or d.initiated):
		var offender := 0 if c.initiated else 1
		rules.sanction(offender,"1.11")
		halt(world,rules.reason+"  ·  Early start",rules.reason=="Red")
		return
	if phase=="Fence":
		world.step(c,d)
		var us := roundi((fence_ticks+1)*1000000.0/240)-elapsed_us
		var stamps := []
		# Preserve the one-foot continuation but exclude a fencer fully off.
		for i in 2:
			var body := world.a if i==0 else world.b
			if absf(body.front.x)>0.805 and absf(body.rear.x)>0.86: cutoff[i] = true
		if world.a.center.z<world.b.center.z-0.28:
			cutoff[0 if -world.a.velocity.z>world.b.velocity.z else 1] = true
		for i in 2:
			if world.hits[i]>=0 and not cutoff[i]:
				var offset := roundi(world.hits[i]*1e6)
				if offset<rules.remaining: stamps.append([elapsed_us+offset,i])
		stamps.sort()
		for stamp in stamps:
			var index: int = stamp[1]
			if not rules.lights[index]:
				rules.signal_hit(index,stamp[0])
				if rules.lights[index]:
					targets[index] = (world.a if index==0 else world.b).w.load_contact.part
		fence_ticks += 1
		elapsed_us += us
		if rules.first>=0:
			rules.remaining = maxi(0,rules.remaining-us)
			if elapsed_us-rules.first>=Rules.WINDOW or rules.remaining==0:
				var previous := rules.score.duplicate()
				rules.decide()
				no_score = previous==rules.score
				if not no_score:
					if rules.lights[0] and rules.lights[1]: doubles += 1
					else: singles[0 if rules.lights[0] else 1] += 1
				halt(world,rules.reason,previous!=rules.score)
			return
		var result := rules.advance(us)
		if result:
			halt(world,result,result!="P-red")
			return
		for i in 2:
			var body := world.a if i==0 else world.b
			if minf(body.front.z*body.side,body.rear.z*body.side)>7.12:
				rules.award(i==1,i==0)
				halt(world,"Rear limit")
				return
			if absf(body.front.x)>0.805 or absf(body.rear.x)>0.86:
				halt(world,"Side line",false,i)
				return
		if world.a.center.z<world.b.center.z-0.28: halt(world,"Passage",false)
		elif world.a.joints.chest.distance_to(world.b.joints.chest)<0.345: halt(world,"Corps-à-corps",false)
		return
	if phase=="Break":
		if skip or wait<=0:
			skip = false
			for body in [world.a,world.b]: body.load_state.step(60,0)
			rules.next_period()
			enter("Walk",0,"")
		else: wait -= dt
		return
	if phase=="Walk" and world.a.center.distance_to(goals[0])<0.003 and world.b.center.distance_to(goals[1])<0.003 and world.a.phase=="ready" and world.b.phase=="ready":
		rules.lights = [false,false]
		targets = [-1,-1]
		cutoff = [false,false]
		enter("Guard",1.0,"En garde !")
	var auto := phase in ["Halt","Decision","Walk","Salute","Final salute"]
	world.step(automatic(world.a,0) if auto else Command.new(),automatic(world.b,1) if auto else Command.new(),false)
	wait -= dt
	if wait>0: return
	match phase:
		"Salute": enter("Guard",1.1,"En garde !")
		"Guard": enter("Ready",rules.rng.randf_range(0.68,1.17),"Prêts ?")
		"Ready": enter("Fence",0.55,"Allez !")
		"Halt": enter("Decision",0.8,reason)
		"Decision":
			if rules.winner>=0: enter("Final salute",1.2,"Salut")
			elif reason=="Break": enter("Break",60,"Repos")
			else: enter("Walk",0,"")
		"Final salute": enter("Finished",0,"")
