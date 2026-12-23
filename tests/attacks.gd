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
	for i in range(-130,200):
		c.move.y = 1. if advancing and i==-33 else 0.
		c.fleche = i==0
		var previous := a.joints
		a.step(c,World.DT)
		var j := a.joints
		jump = maxf(jump,j.hip.distance_to(previous.hip))
		error = maxf(error,bone_error(a))
		if a.phase=="cross":
			if j.bankle.y>.23 and (j.hip-j.bankle).dot(a.forward)>.56 and a.lean>.36:
				push = push or (j.fankle.y<.081 and j.off.y>j.free.y+.10 and j.btoe.y<j.bankle.y-.10)
			if j.fankle.y>.12 and j.ftoe.y<.085: rolled = true
			if (j.bankle-j.fankle).dot(a.forward)>.1: passed = true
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
