extends RefCounted
const Body = preload("res://simulation/biomechanics/athlete.gd")
const Command = preload("res://controllers/command.gd")
func run(test: Callable) -> void:
	for side in [-1.,1.]:
		for hand in [-1.,1.]:
			for french in [false,true]:
				check_guard(test,Body.new(side,hand,french))
	var a := Body.new()
	var b := Body.new(1,-1)
	test.call(is_equal_approx(a.w.palm.x,-b.w.palm.x),"mirror")
	var c := Command.new()
	c.lunge = true
	var rear := a.rear
	for i in 180: a.step(c,1.0/240)
	test.call(a.phase=="lunged" and a.rear==rear,"commitment and no repeat")
	test.call(absf(a.joints.shoulder.distance_to(a.joints.elbow)-a.cfg.upper_arm)<0.001,"elbow")
	c.lunge = false
	c.move.y = -1
	for i in 110: a.step(c,1.0/240)
	test.call(a.front.distance_to(rear+a.stride)<0.01,"backward recovery")
	a.load_state.step(5,2)
	var tired := a.load_state.value
	a.load_state.step(10,0)
	test.call(tired>0 and a.load_state.value<tired,"rest")

func check_guard(test: Callable,body: Body) -> void:
	var c := Command.new()
	var start := body.w.tip()
	for i in 240:
		c.tick = i
		body.step(c,1./240.)
	var j := body.joints
	var forearm: Vector3 = j.hand-j.elbow
	var blade := body.w.tip()-body.w.guard
	var forearm_pitch := rad_to_deg(atan2(forearm.y,forearm.dot(body.forward)))
	var blade_pitch := rad_to_deg(atan2(blade.y,blade.dot(body.forward)))
	test.call((j.elbow-j.shoulder).dot(body.forward)>.09 and (j.hand-j.shoulder).dot(body.forward)>.43
			and j.hand.y<j.shoulder.y-.15,"bent weapon arm carries the hand forward below the shoulder")
	test.call(forearm_pitch>10. and forearm_pitch<19. and blade_pitch>20. and blade_pitch<24.,
			"side-view forearm and blade rise match the en garde reference")
	test.call(start.distance_to(body.w.tip())<.01,"a new weapon starts on its guard line without a swing")
	var rest: Vector3 = j.shoulder-j.chest
	c.hand.x = -.32*body.hand
	c.aim = Vector2(.06*body.hand,1.28)
	c.extension = 1.
	for i in 120:
		c.tick += 1
		body.step(c,1./240.)
	j = body.joints
	var turned: Vector3 = j.shoulder-j.chest
	test.call(is_equal_approx(turned.length(),rest.length()) and (turned-rest).dot(body.forward)>.03
			and absf(j.elbow.distance_to(j.shoulder)-body.cfg.upper_arm)<.001
			and absf(j.elbow.distance_to(j.hand)-body.cfg.forearm)<.001,
			"cross-body extension rotates the shoulder without stretching the arm")
	test.call(absf((j.hand-j.chest).dot(body.lateral)+.14)<.001
			and absf((body.w.requested-j.chest).dot(body.lateral)-.06)<.001,
			"turning the shoulder preserves the lateral hand and point commands")
