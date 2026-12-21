extends RefCounted
const Body = preload("res://simulation/biomechanics/athlete.gd")
const Command = preload("res://controllers/command.gd")
func run(test: Callable) -> void:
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
