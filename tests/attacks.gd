extends RefCounted
const Body = preload("res://simulation/biomechanics/athlete.gd")
const Command = preload("res://controllers/command.gd")
const World = preload("res://simulation/world.gd")
const Replay = preload("res://replay/touch_replay.gd")
const Director = preload("res://referee/director.gd")

func run(check: Callable) -> void:
	for hand in [-1.,1.]:
		for extension in [.25,1.]:
			lunge(check,hand,extension)
			fleche(check,hand,extension,false)
		fleche(check,hand,1.,true)
	for crossing in [false,true]: replay_attack(check,crossing)
	for fatigue in [0.,.75]:
		for instant in [110,149,185,222]:
			braking(check,instant,fatigue)
	for lane in [-1.,0.,1.]: pass_or_block(check,lane)
	pass_or_block(check,-1.,true)
	for counter_tick in [185,235]:
		var w := World.new()
		var run := Command.new()
		var counter := Command.new()
		run.aim = Vector2(.68,.76)
		counter.aim = Vector2(0.,1.27)
		for i in 360:
			run.fleche = i==0
			run.fleche_held = i<151
			counter.extension = 1. if i>counter_tick-66 else .4
			counter.lunge = i==counter_tick
			w.step(run,counter)
			if w.hits[1]>=0: break
		check.call(w.hits[1]>=0 and w.a.phase==("brake" if counter_tick==185 else "settle"),"an open line stays vulnerable during braking and settling")

func braking(check: Callable,instant: int,fatigue: float) -> void:
	var a := Body.new(1.,1.)
	var c := Command.new()
	a.load_state.value = fatigue
	c.fleche_held = true
	for i in instant:
		c.fleche = i==0
		a.step(c,World.DT)
	var leading := a.lead
	var at := a.center.z
	var time := 0.
	var arm_jump := 0.
	while time<1.2 and a.phase!="ready":
		c.fleche_held = false
		c.lunge = time>.15 and time<.2
		c.fleche = c.lunge
		c.bounce = c.lunge
		c.extension = 1.
		c.aim = Vector2(-.26,1.14)
		var old := a.joints
		a.step(c,World.DT)
		arm_jump = maxf(arm_jump,maxf(a.joints.off.distance_to(old.off),a.joints.off_elbow.distance_to(old.off_elbow)))
		time += World.DT
	check.call(arm_jump<.05,"the free arm follows either braking leg without snapping")
	var travel := at-a.center.z
	var l := Body.new(1.,1.)
	var action := Command.new()
	l.load_state.value = fatigue
	for i in 100:
		action.lunge = i==0
		l.step(action,World.DT)
	var push := l.center.z
	action.move.y = -1.
	var recovery := 0.
	while l.phase!="ready" and recovery<1.:
		l.step(action,World.DT)
		recovery += World.DT
	print("Stop | lead ",leading," load ",fatigue," flèche s ",snappedf(time,.001)," m ",snappedf(travel,.001)," lunge s ",snappedf(recovery,.001)," m ",snappedf(l.center.z-push,.001))
	check.call(time>recovery+.14 and time>=.64 and time<=.91 and travel>.3,"brake duration and forward commitment on either foot")
	a.step(c,World.DT)
	check.call(a.phase=="ready" and a.w.extension>.97 and a.w.tip().x<a.w.guard.x,"weapon stays live and extra attack taps expire")
	c.move.y = -1.
	a.step(c,World.DT)
	check.call(a.phase=="step" and a.f1.z>a.front.z,"a held retreat starts when balanced")

func pass_or_block(check: Callable,lane: float,score := false) -> void:
	var w := World.new()
	var ref := Director.new()
	ref.enter("Fence",0.,"")
	var c := Command.new()
	var d := Command.new()
	c.aim = Vector2(-.78 if lane<0 and not score else .78,.5)
	d.aim = Vector2(-.78 if lane==0 else .78*lane,.5)
	var start := w.b.center
	for i in 550:
		c.fleche = i==0
		c.fleche_held = true
		c.move.x = lane if i<180 else 0.
		ref.step(w,c,d)
		if ref.phase=="Decision": break
	print("Runout | lane ",lane," ",ref.reason," ",ref.rules.score," offset ",w.a.center.x)
	if score: check.call(ref.reason=="Touche" and ref.rules.score==[1,0],"point landing during a pass ends the flèche")
	else: check.call(ref.reason==("Passage" if lane else "Corps-à-corps") and ref.rules.score==[0,0],"pass on either side or stop on body contact")
	check.call(w.b.center==start and not w.a.sprinting,"no push or phantom continuation during halt")

func bone_error(a: Body) -> float:
	var j := a.joints
	var error := 0.
	for prefix in ["f","b"]:
		var knee: Vector3 = j[prefix+"knee"]
		error = maxf(error,absf(knee.distance_to(j[prefix+"hip"])-a.cfg.thigh))
		error = maxf(error,absf(knee.distance_to(j[prefix+"ankle"])-a.cfg.shin))
	return error

func lunge(check: Callable,hand: float,extension: float) -> void:
	var a := Body.new(1.,hand)
	var c := Command.new()
	c.extension = extension
	c.depth = .74
	var rear := a.rear
	var front := a.front
	var jump := 0.
	var rise := 0.
	var error := 0.
	for i in 130:
		c.lunge = i==0
		if i==30: c.depth = 1.03
		var previous := a.joints
		a.step(c,World.DT)
		jump = maxf(jump,previous.fankle.distance_to(a.joints.fankle))
		rise = maxf(rise,a.joints.hip.y-previous.hip.y)
		error = maxf(error,bone_error(a))
	var j := a.joints
	check.call(a.phase=="lunged" and a.rear==rear and is_equal_approx(front.distance_to(a.front),1.03),
			"late depth change reaches the selected lunge without moving rear foot")
	check.call(jump<.035 and rise<.001 and error<.0001,"smooth descent through landing and fixed leg lengths")
	check.call(absf((j.fknee-j.fankle).dot(a.forward))<.065 and absf(j.fknee.y-j.fhip.y)<.08,
			"deep lunge has a near-vertical front shin and low thigh")
	check.call(j.bhip.distance_to(j.bankle)>.93 and j.off.distance_to(j.free)>.66,
			"rear leg straightens and free arm opens")
	check.call((j.hand.distance_to(j.shoulder)>.65)==(extension==1.),"lunge obeys weapon arm input")

func fleche(check: Callable,hand: float,extension: float,advancing: bool) -> void:
	var a := Body.new(-1.,hand)
	var c := Command.new()
	c.extension = extension
	var jump := 0.
	var error := 0.
	var push := false
	var passed := false
	var rolled := false
	var airborne := false
	var heel_fold := false
	for i in range(-130,455):
		c.move.y = 1. if advancing and i==-33 else 0.
		c.fleche = i==0
		if i==230: check.call(a.phase=="sprint","a missed flèche keeps running beyond two steps")
		c.fleche_held = i>=0 and i<235
		if i==310: check.call(a.phase!="ready","committed brake takes longer than a quick reverse")
		var previous := a.joints
		a.step(c,World.DT)
		var j := a.joints
		jump = maxf(jump,j.hip.distance_to(previous.hip))
		error = maxf(error,bone_error(a))
		if a.phase=="run" and j.fankle.y>.385 and (j.hip-j.fankle).dot(a.forward)>.15: heel_fold = true
		if a.phase=="cross":
			if a.front.y>.012 and a.rear.y>.012: airborne = true
			if j.bankle.y>.23 and (j.hip-j.bankle).dot(a.forward)>.56 and a.lean>.36:
				push = push or (j.fankle.y<.081 and j.off.y>j.free.y+.10 and j.btoe.y<j.bankle.y-.10)
			if j.fankle.y>.12 and j.ftoe.y<.085: rolled = true
			if (j.bankle-j.fankle).dot(a.forward)>.1: passed = true
	check.call(airborne and heel_fold,"the crossover leaves the strip briefly and the trailing heel folds up")
	check.call(push and passed and rolled,"flèche drives off the front foot then crosses over")
	check.call(error<.0001 and jump<.025,"flèche keeps leg lengths without pulling hips down on takeoff")
	check.call(a.phase=="ready" and absf(a.w.extension-extension)<.001 and absf(a.lean)<.001,
			"runout regains guard with the chosen extension")

# Verify the rendered landmarks at a physical switch closure, before either
# weapon withdraws. No animation state should be inferred from the live body.
func replay_attack(check: Callable,crossing: bool) -> void:
	var w := World.new(-1,1.,false,-1.,false)
	var distance := 2.56 if crossing else 2.747
	for athlete in [w.a,w.b]:
		var offset: Vector3 = athlete.forward*(2.41-distance*.5)
		athlete.center += offset
		athlete.front += offset
		athlete.rear += offset
		athlete.origin = athlete.center
		athlete.w.initialized = false
	var a := Command.new()
	var b := Command.new()
	a.aim = Vector2(.53,.87)
	b.aim = Vector2(0.,1.25)
	b.speed = 3.7
	b.depth = 1.03
	var clip := Replay.new()
	var ref := Director.new(23)
	ref.enter("Fence",.5,"Allez !")
	var hit_pose := {}
	for i in range(-250,130):
		a.tick = i+250
		b.tick = i+250
		b.extension = 1. if i>=-65 else .25
		b.fleche = i==0 and crossing
		b.fleche_held = i>=0 and crossing
		b.lunge = i==0 and not crossing
		ref.step(w,a,b)
		clip.capture(w,ref.rules.lights,ref.rules.score)
		if w.hits[1]>=0: hit_pose = w.b.joints.duplicate()
		if ref.phase=="Halt": break
	check.call(ref.rules.score==[0,1] and clip.begin(w,ref.rules.lights,ref.rules.score),"physical attack starts replay")
	if not clip.playing: return
	clip.cursor = clip.last_tick
	clip.pose()
	var j := clip.b.joints
	check.call(j==hit_pose and clip.b.w.tip().is_equal_approx(clip.touches[1].point),"review preserves impact pose and tip")
	check.call(j.bankle.y>.24 if crossing else j.hip.y<.54,"capture the raised trailing foot or deep lunge")
