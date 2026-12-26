extends RefCounted
## Lesson coordinates in metres, mirrored from the defender's weapon side.
## The markers are visual references only. Only the partner receives commands.
const World = preload("res://simulation/world.gd")
const Command = preload("res://controllers/command.gd")
const NAMES := ["Prime","Seconde","Tierce","Quarte","Quinte","Sixte","Septime","Octave","Neuvième"]
const LINES := [
	# Partner aim, guard marker, aim marker, end of sweep, measure, cue tick, coaching cue
	[Vector2(-.04,1.27),Vector2(.04,.34),Vector2(.10,.59),Vector2(-.29,.36),2.60,282,"High guard, point down across your body."],
	[Vector2(.05,.96),Vector2(-.285,0),Vector2(-.48,.73),Vector2(.08,0),2.54,295,"Take the low outside line, point down."],
	[Vector2(.11,1.33),Vector2(-.285,0),Vector2(-.23,1.65),Vector2(.08,0),2.54,295,"Carry the point up and out to the weapon side."],
	[Vector2(-.04,1.33),Vector2.ZERO,Vector2(.22,1.65),Vector2(-.32,0),2.60,295,"Close the inside line with the point high."],
	[Vector2(0,1.11),Vector2.ZERO,Vector2(0,.88),Vector2(-.30,0),2.58,292,"Slant the blade down across the body."],
	[Vector2(.11,1.33),Vector2(-.285,0),Vector2(-.40,1.68),Vector2(.05,0),2.54,286,"Close outside with the point above the guard."],
	[Vector2(0,1.10),Vector2.ZERO,Vector2(.32,.64),Vector2(-.29,0),2.60,288,"Protect the low inside line, point down."],
	[Vector2(.05,.96),Vector2(-.285,0),Vector2(-.44,.72),Vector2(.08,0),2.54,295,"Carry the low point out to the weapon side."],
	[Vector2(-.04,1.53),Vector2(.02,0),Vector2(-.78,.86),Vector2(.02,.46),2.60,270,"Lift above the mask, blade across the top."]
]
var number: int
var attack: Vector2
var start: Vector2
var aim: Vector2
var finish: Vector2
var distance: float
var cue: int
var tip: String
var pronate: bool
var clock := -1
var loaded := 0
var aligned := false
var turned := false
var first := -1.
var bell_first := false
var direction: Vector3

func _init(n: int,hand: float,speed: float) -> void:
	number = n
	var line: Array = LINES[n-1]
	var flip := Vector2(hand,1.)
	attack = line[0]*Vector2(-hand,1.)
	start = line[1]*flip
	aim = line[2]*flip
	finish = line[3]*flip
	distance = line[4]
	# Start a slower sweep earlier in the same attack.
	# Fraction of each sweep travelled before it intercepts the incoming line.
	var fraction: float = {1:.48,5:.33,7:.58}.get(n,.70)
	cue = line[5]-roundi(fraction*start.distance_to(finish)*(1./speed-1./1.5)/World.DT)
	tip = line[6]
	pronate = n in [1,2,3,5]
	direction = Vector3.UP if n==9 else Vector3.RIGHT*signf(finish.x-start.x)

func command(w: World) -> Command:
	var d := Command.new() if clock<0 else w.drills.step(World.DT)
	d.aim = attack
	if clock<=239: d.extension = .18
	if clock==122: d.move.y = 1.
	return d

func pose(w: World) -> bool:
	var blade := w.a.w
	var x := blade.guard.x*w.a.hand
	var y := blade.guard.y
	var point := blade.tip()-blade.guard
	var across := point.x*w.a.hand
	var roll := blade.roll*w.a.hand
	if (pronate and roll>-.90) or (not pronate and roll<.22): return false
	match number:
		1: return x<.01 and y>1.42 and point.y<-.30 and across<-.06
		2,8: return x>.13 and y<1.38 and point.y<-.18 and absf(across)<.22
		3: return x>.13 and y<1.42 and point.y>.16 and across>.025
		4: return x<-.025 and point.y>.15 and across<-.015
		5: return x<-.025 and across<-.17 and point.y<-.075
		6: return x>.13 and y<1.42 and point.y>.16 and absf(across)<.165
		7: return x<-.025 and absf(across)<.22 and point.y<-.2
		9: return y>w.a.joints.head.y and across<-.35 and absf(point.y)<.24
	return false

func observe(w: World) -> void:
	if clock<cue or clock>384: return
	if first<0. and w.collision.guard_hit: bell_first = true
	if w.collision.normal_force>0:
		if first<0.: first = w.collision.distance_from_guard
		if w.collision.distance_from_guard<=.45: loaded += 1
	if loaded<3: return
	# Compare with the attacker's requested straight line through their guard.
	var b := w.b.w
	var straight: Vector3 = b.guard+b.guard.direction_to(b.requested)*b.cfg.blade_length
	if (b.tip()-straight).dot(direction)>.085: turned = true
	var offset := w.a.w.offset-start
	if Vector3(offset.x,offset.y,0).dot(direction)>.18 and pose(w): aligned = true

func correction() -> String:
	if bell_first: return "The bell arrived first. Meet the blade sooner."
	if first<0.: return "No blade contact. Sweep as soon as the cue appears."
	if loaded<3: return "Catch nearer your guard, on the strong half."
	if not aligned: return "Check the finish. "+tip
	if not turned: return "Keep sweeping until their point turns clear."
	return ""
