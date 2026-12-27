extends RefCounted
## Test-only input traces for the nine lines in the reference chart.
## Each paired trial changes only whether the defender makes the final drag.
const World = preload("res://simulation/world.gd")
const Human = preload("res://input/human.gd")
const Controls = preload("res://tests/controls.gd")

class Line:
	var title: String
	var attack: Vector2
	var start: Vector2
	var aim: Vector2
	var finish: Vector2
	var roll_ticks: int
	var measure: float
	var cue: int

	func _init(label: String,target: Vector2,offset: Vector2,point: Vector2,end: Vector2,
			roll: int,distance: float,tick: int) -> void:
		title = label
		attack = target
		start = offset
		aim = point
		finish = end
		roll_ticks = roll
		measure = distance
		cue = tick

# Coordinates are in metres in the defender's frame. Positive X faces
# the weapon side. Negative roll duration means hold Q, positive means E.
var lines: Array[Line] = [
	Line.new("Prime",Vector2(-.04,1.27),Vector2(.04,.34),Vector2(.10,.59),Vector2(-.29,.36),-78,2.60,282),
	Line.new("Seconde",Vector2(.05,.96),Vector2(-.285,0),Vector2(-.48,.73),Vector2(.08,0),-78,2.54,295),
	Line.new("Tierce",Vector2(.11,1.33),Vector2(-.285,0),Vector2(-.23,1.65),Vector2(.08,0),-78,2.54,295),
	Line.new("Quarte",Vector2(-.04,1.33),Vector2.ZERO,Vector2(.22,1.65),Vector2(-.32,0),26,2.60,295),
	Line.new("Quinte",Vector2(0,1.11),Vector2.ZERO,Vector2(0,.88),Vector2(-.30,0),-78,2.58,292),
	Line.new("Sixte",Vector2(.11,1.33),Vector2(-.285,0),Vector2(-.40,1.68),Vector2(.05,0),24,2.54,286),
	Line.new("Septime",Vector2(0,1.10),Vector2.ZERO,Vector2(.32,.64),Vector2(-.29,0),31,2.60,288),
	Line.new("Octave",Vector2(.05,.96),Vector2(-.285,0),Vector2(-.44,.72),Vector2(.08,0),32,2.54,295),
	Line.new("Neuvième",Vector2(-.04,1.53),Vector2(.02,0),Vector2(-.78,.86),Vector2(.02,.46),24,2.60,270)
]

var french := false
var other_grip := false

func setup(line: Line,hand: float,enemy: float) -> World:
	# The regular drill uses a pistol grip. Test both opponent grips on
	# the same centre line, with an approach step before the lunge.
	var world := World.new(-1,hand,french,enemy,other_grip)
	world.drills = World.Drills.new(World.Drills.ATTACK)
	world.drills.place(world.a,world.b)
	# Compare the same effective attack reach for the longer French grip.
	var spacing := line.measure+(.05 if other_grip else 0.)
	for body in [world.a,world.b]:
		var shift: Vector3 = body.forward*(1.30-.5*spacing-(.36 if body==world.b else 0.))
		shift.x = -body.center.x
		body.front += shift
		body.rear += shift
		body.center += shift
	return world

func drag(h: Human,travel: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.screen_relative = travel*Vector2(1,-1)/.0014
	h.event(motion)

func advance(w: World,h: Human,line: Line,i: int,defend: bool) -> Array:
	var flip := Vector2(w.a.hand,1.)
	var roll := KEY_Q if line.roll_ticks<0 else KEY_E
	if i==4:
		if line.roll_ticks: h.event(Controls.key(roll))
		h.event(Controls.key(KEY_SHIFT))
		h.event(Controls.mouse(MOUSE_BUTTON_RIGHT))
		drag(h,line.start*flip)
		h.event(Controls.mouse(MOUSE_BUTTON_RIGHT,false))
		h.event(Controls.key(KEY_SHIFT,false))
		drag(h,line.aim*flip-h.c.aim)
	if line.roll_ticks and i==4+absi(line.roll_ticks): h.event(Controls.key(roll,false))
	var elapsed := i-line.cue
	if defend:
		if elapsed==0:
			h.event(Controls.key(KEY_SHIFT))
			h.event(Controls.mouse(MOUSE_BUTTON_LEFT))
		if elapsed>=0 and elapsed<24 and elapsed%4==0:
			drag(h,(line.finish-line.start)*flip/(6.*h.sweep_sensitivity))
		if elapsed==24:
			h.event(Controls.key(KEY_SHIFT,false))
			h.event(Controls.mouse(MOUSE_BUTTON_LEFT,false))
	var incoming := w.drills.step(World.DT)
	incoming.aim = line.attack*Vector2(-w.a.hand,1.)
	# This fixture adds an advance from further away. Keep its original
	# short-arm preparation so the blades clear during the approach.
	if w.drills.time<=1.: incoming.extension = .18
	if i==122: incoming.move.y = 1.
	var own := h.sample(i,w.a.w.extension)
	w.step(own,incoming)
	return [own,incoming]

# Read the solved guard, forearm and tip at the time the unopposed attack
# would land. A commanded pose alone cannot satisfy this check.
func in_position(w: World,number: int) -> bool:
	var weapon := w.a.w
	var x := weapon.guard.x*w.a.hand
	var y := weapon.guard.y
	var point := weapon.tip()-weapon.guard
	var across := point.x*w.a.hand
	var roll := weapon.roll*w.a.hand
	if number in [1,2,3,5]:
		if roll> -1.: return false
	elif roll<.25: return false
	match number:
		1: return x<0. and y>1.45 and point.y<-.35 and across<-.1
		2,8: return x>.15 and y<1.35 and point.y<-.2 and absf(across)<.15
		3: return x>.15 and y<1.40 and point.y>.2 and across>.05
		6: return x>.15 and y<1.40 and point.y>.2 and absf(across)<.12
		4: return x<-.05 and point.y>.2 and across<-.05
		5: return x<-.05 and across<-.20 and point.y<-.1
		7: return x<-.05 and absf(across)<.20 and point.y<-.25
		9: return y>w.a.joints.head.y and across<-.4 and absf(point.y)<.20
	return false

func trial(line: Line,number: int,hand: float,enemy: float,test: Callable) -> bool:
	var label := "%s %s/%s"%[line.title,"R" if hand>0 else "L","R" if enemy>0 else "L"]
	label += " %s/%s"%["French" if french else "pistol","French" if other_grip else "pistol"]
	var open := setup(line,hand,enemy)
	var h := Human.new()
	var mark := -1
	var clean := true
	for i in 570:
		advance(open,h,line,i,false)
		if open.collision.normal_force>0 or open.collision.guard_hit: clean = false
		if open.hits[1]>=0:
			mark = i
			break
	var live := setup(line,hand,enemy)
	h = Human.new()
	var control := clean and mark>line.cue and live.a.hand==hand and live.b.hand==enemy
	control = control and live.a.w.french==french and live.b.w.french==other_grip
	test.call(control,label+" straight attack scores without blade or guard contact")
	if not control: return false
	var first := -1
	var bell := -1
	var distance := -1.
	var loaded := 0
	var aligned := false
	var clear := true
	var movement := 0.
	for i in 570:
		advance(live,h,line,i,true)
		if live.hits[0]>=0 or live.hits[1]>=0: clear = false
		if live.collision.guard_hit and bell<0: bell = i
		if live.collision.normal_force>0 and i<mark:
			loaded += 1
			if first<0:
				first = i
				distance = live.collision.distance_from_guard
		if i==mark:
			aligned = in_position(live,number)
			var delta := live.b.w.tip()-open.b.w.tip()
			movement = delta.x*hand*(1. if number in [2,3,6,8] else -1.)
			if number==9: movement = delta.y
	var steel := first>=line.cue and loaded>=3 and distance>0. and distance<.45 and (bell<0 or first<bell)
	test.call(steel,label+" takes the attack on the forte before any bell contact")
	test.call(aligned,label+" guard, roll and blade orientation")
	test.call(clear and movement>.10,label+" turns the point clear through withdrawal")
	print("%s | open %s tick %d | steel %d at %.3f m | deflection %.3f m | pose %s | clear %s"%[
			label,open.a.TARGET_NAMES[open.b.w.load_contact.part],mark,first,distance,movement,aligned,clear])
	return steel and aligned and clear and movement>.10

func run(test: Callable) -> void:
	for defender in [false,true]:
		french = defender
		other_grip = false
		for hand in [-1.,1.]:
			check_riposte(test,hand,383,Vector2(0,1.23),true)
			check_riposte(test,hand,358,Vector2(.06,1.28))
			check_riposte(test,hand,383,Vector2(.06,1.28))
			check_riposte(test,hand,405,Vector2(.10,1.32))
		for attacker in [false,true]:
			other_grip = attacker
			check_pair(test)

# Start an extension while holding quarte. Return only the point in
# six mouse reports. As the distance closes, the attacking blade can
# slide from the forte onto the defender's bell. Require real pressure.
func check_riposte(test: Callable,hand: float,at: int,aim: Vector2,manual := false) -> void:
	var line := lines[3]
	var feed := Line.new(line.title,Vector2(-.09,1.33),line.start,line.aim,line.finish,
			line.roll_ticks if manual else 0,line.measure,line.cue)
	var w := setup(feed,hand,hand)
	var h := Human.new()
	h.weapon_hand = hand
	var pressure := 0.
	var covered := 0
	var gap := 0
	var longest := 0
	var scored := -1
	var conceded := false
	for i in 538:
		var elapsed := i-at
		if elapsed==0: h.event(Controls.mouse(MOUSE_BUTTON_LEFT))
		if elapsed>=0 and elapsed<24 and elapsed%4==0:
			drag(h,(aim*Vector2(hand,1.)-h.c.aim)/(6.-elapsed/4.))
		advance(w,h,feed,i,true)
		if w.hits[1]>=0: conceded = true
		if scored>=0:
			if i-scored>=10: break # Include the double-touch window.
			continue
		if elapsed<0: continue
		var steel := w.collision.normal_force>0.
		if elapsed<55 and steel and w.collision.distance_from_guard<.45: pressure += World.DT
		var bell := w.collision.guard_force>0. and w.collision.guard_location.distance_to(w.a.w.guard)<.105
		if steel or bell:
			covered += 1
			gap = 0
		else:
			gap += 1
			longest = maxi(longest,gap)
		if w.hits[0]>=0: scored = i
	var label := "same-hand %s French %s return tick %d"%[hand,french,at]
	test.call(scored>=at and not conceded,"single riposte after quarte, "+label)
	test.call(pressure>=.050 and covered>=.70*(scored-at+1) and longest*World.DT<.05 and gap<=3,
			"forte then bell pressure through the touch, "+label)

func check_pair(test: Callable) -> void:
	var passed := 0
	for i in lines.size():
		for hand in [1.,-1.]:
			for enemy in [1.,-1.]:
				if trial(lines[i],i+1,hand,enemy,test): passed += 1
	print("Parries verified ",passed," / 36, ","French" if french else "pistol"," vs ","French" if other_grip else "pistol")
