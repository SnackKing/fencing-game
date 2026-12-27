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

func step(c: Command,d: Command,active := true) -> void:
	if drills and drills.halt_reason: return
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
	if drills:
		if drills.mode==Drills.SPARRING: drills.check_spacing(a,b)
		drills.observe(a.w,collision,hits[1]>=0,DT)
		for i in 2:
			if hits[i]>=0:
				drills.hits[i] += 1
				drills.last = drills.time
