extends SceneTree
## Reproducible input examples, never loaded by gameplay. Run separately
## from the parry-only suite because each return needs its own open control.
const Lines = preload("res://tests/parry_lines.gd")
const Human = preload("res://input/human.gd")
const Controls = preload("res://tests/controls.gd")
const World = preload("res://simulation/world.gd")
const Rules = preload("res://rules/bout.gd")
var cases := Lines.new()

# For each parry the first row is same-hand, the second opposite-hand.
# Columns are defender/attacker pistol-pistol, pistol-French, French-pistol,
# French-French. Each vector is (attacker's lateral placement, return x,
# return height, change of starting distance), in metres. Mirror with the
# defender. Aim at a fixed line, with no access to the live opponent.
const CENTRE := Vector4(0,0,1.25,0)
const HIGH := Vector4(0,0,1.28,0)
const STRAIGHT := [CENTRE,CENTRE,CENTRE,CENTRE]
const FEEDS := [
	# Prime
	[Vector4(.24,.24,1.30,0),Vector4(.18,.18,1.34,-.05),Vector4(.24,.24,1.30,0),Vector4(.18,.18,1.30,0)],
	[Vector4(0,0,1.32,0),Vector4(-.18,-.18,1.30,-.05),Vector4(0,0,1.32,0),Vector4(-.18,.08,1.28,-.05)],
	STRAIGHT,STRAIGHT, # Seconde
	STRAIGHT, # Tierce
	[Vector4(-.18,-.18,1.28,0),Vector4(-.24,-.24,1.28,0),Vector4(-.24,-.15,1.28,0),Vector4(-.24,-.24,1.28,0)],
	[CENTRE,HIGH,CENTRE,Vector4(0,0,1.23,0)],STRAIGHT, # Quarte
	# Quinte
	[Vector4(.24,0,1.25,0),Vector4(.24,.24,1.28,0),Vector4(.24,0,1.25,0),Vector4(.24,0,1.25,0)],
	[CENTRE,HIGH,CENTRE,CENTRE],
	STRAIGHT, # Sixte
	[Vector4(-.24,0,1.25,0),Vector4(-.24,-.24,1.28,0),Vector4(-.24,-.15,1.28,0),Vector4(-.24,-.15,1.28,0)],
	# Septime
	[Vector4(.30,0,1.25,0),Vector4(.30,.30,1.28,0),Vector4(.24,.24,1.28,0),Vector4(.24,0,1.25,0)],
	[Vector4(0,0,1.23,0),HIGH,CENTRE,CENTRE],
	STRAIGHT,STRAIGHT, # Octave
	# Neuvième
	[Vector4(.36,.36,1.30,0),Vector4(.36,.36,1.30,-.05),Vector4(.39,.39,1.21,-.02),Vector4(.39,.39,1.32,-.05)],
	[Vector4(0,0,1.30,0),Vector4(0,0,1.30,0),Vector4(-.12,-.12,1.26,0),Vector4(-.06,0,1.34,0)]
]

func place(line: Lines.Line,hand: float,other: float,lane: float) -> World:
	var w := cases.setup(line,hand,other)
	var shift := Vector3(hand*lane,0,0)
	w.b.front += shift
	w.b.rear += shift
	w.b.center += shift
	return w

func trial(number: int,hand: float,other: float,kit: int) -> bool:
	cases.french = kit>=2
	cases.other_grip = kit%2==1
	var mixed := hand!=other
	var setup: Vector4 = FEEDS[2*(number-1)+int(mixed)][kit]
	var src := cases.lines[number-1]
	var line := Lines.Line.new(src.title,src.attack-Vector2(setup.x,0),src.start,src.aim,src.finish,
			src.roll_ticks,src.measure+setup.w,src.cue)
	var at := 365
	if number==9:
		at = 360
		if cases.french and not mixed: at = 380 if cases.other_grip else 370
	var lean := number in [1,9] or (mixed and number in [2,8])
	var aim := Vector2(setup.y*hand,setup.z)
	var open := place(line,hand,other,setup.x)
	var h := Human.new()
	h.weapon_hand = hand
	var mark := -1
	var clean := true
	for i in 440:
		cases.advance(open,h,line,i,false)
		if open.collision.normal_force>0. or open.collision.guard_hit: clean = false
		if open.hits[1]>=0:
			mark = i
			break

	var w := place(line,hand,other,setup.x)
	h = Human.new()
	h.weapon_hand = hand
	var initial := 0
	var aligned := false
	var turned := 0.
	var loaded := 0
	var covered := 0
	var gap := 0
	var longest := 0
	var scored := -1
	var received := false
	var extended := false
	for i in 550:
		var t := i-at
		if t==0:
			if lean: h.event(Controls.key(KEY_R))
			h.event(Controls.mouse(MOUSE_BUTTON_LEFT))
		if t>=0 and t<24 and t%4==0:
			cases.drag(h,(aim-h.c.aim)/(6.-t/4.))
		cases.advance(w,h,line,i,true)
		if w.hits[1]>=0: received = true
		if i==mark:
			var delta := w.b.w.tip()-open.b.w.tip()
			turned = delta.x*hand*(1. if number in [2,3,6,8] else -1.)
			if number==9: turned = delta.y
		if scored>=0:
			# The first touch can be late in its tick. Check one extra
			# sample beyond the rounded-up lockout duration.
			if i-scored>ceili(Rules.WINDOW*1e-6/World.DT): break
			continue
		var steel := w.collision.normal_force>0.
		var forte := steel and w.collision.distance_from_guard<.45
		var bell := w.collision.guard_force>0. and w.collision.guard_location.distance_to(w.a.w.guard)<.105
		gap = 0 if steel or bell else gap+1
		if t<0:
			if forte: initial += 1
			if t==-1: aligned = cases.in_position(w,number) and gap<=3
			if w.hits[0]>=0: clean = false
			continue
		if t<55 and forte: loaded += 1
		if steel or bell: covered += 1
		longest = maxi(longest,gap)
		if w.hits[0]>=0:
			scored = i
			extended = w.a.w.extension>World.Command.GUARD_EXTENSION+.1
	var fraction := float(covered)/maxi(1,scored-at+1)
	var valid := clean and mark>line.cue and initial>=3 and aligned and turned>.10
	valid = valid and extended and not received and scored>at and loaded*World.DT>=.050
	valid = valid and fraction>=.80 and longest*World.DT<.050 and gap==0
	print("%s %s %s/%s %s/%s | open %d | pose %s | turn %.3f m | forte %d | coverage %.3f | gaps %d/%d | hit %d | received %s"%[
			"PASS" if valid else "FAIL",src.title,"R" if hand>0 else "L","R" if other>0 else "L",
			"F" if cases.french else "P","F" if cases.other_grip else "P",mark,aligned,turned,loaded,
			fraction,longest,gap,scored,received])
	return valid

func _initialize() -> void:
	var passed := 0
	for n in range(1,10):
		for hand in [-1.,1.]:
			for other in [-1.,1.]:
				for kit in 4:
					if trial(n,hand,other,kit): passed += 1
	print("Opposition verified ",passed," / 144")
	quit(int(passed!=144))
