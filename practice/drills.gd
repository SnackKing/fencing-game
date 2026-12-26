extends RefCounted
const Command = preload("res://controllers/command.gd")
const Target = preload("res://practice/target.gd")
const ATTACK := 3
const BLADE_WORK := 5
const CONTACT_RESET := .10 # s of separation between practice exchanges
const NAMES := ["Precision","Moving target","Mannequin","Attack drill","Free sparring","Blade work"]
var target := Target.new()
var mode: int
var hits := [0,0]
var time := 0.0
var last := -2.0
var partner_hand := 1.0
var peak_speed := 0.0
var peak_force := 0.0
var speed_time := -1.0
var force_time := -1.0
var attacking := false
var touch_received := false
var blade_distance := -1.0
var last_blade_distance := -1.0
var blade_time := 0.
var blade_loaded := false
var release_to_hit := 0.
var last_blade_time := -1.
var last_pressure := -1.
var guard_contact := false

func _init(id: int) -> void:
	mode = id
func place(a,b) -> void:
	partner_hand = b.hand
	var distance := 0.76 if mode<=1 else (0.92 if mode==2 else 1.48)
	if mode==ATTACK: distance = 1.30
	if mode==BLADE_WORK: distance = 1.09
	for body in [a,b]:
		var delta: Vector3 = -body.forward*distance-body.center
		# Opposite weapon hands occupy the same line at this short measure.
		# Stagger the feet slightly so the blades start clear in neutral guard.
		if mode==ATTACK and body==b and a.hand!=b.hand: delta -= a.lateral*.04
		body.front += delta
		body.rear += delta
		body.center += delta
		body.w.initialized = false
	target.center.z = -0.80
func step(dt: float) -> Command:
	time += dt
	var c := Command.new()
	c.tick = roundi(time*240)
	if mode==1:
		target.center.x = 0.34*sin(time*1.85)
		target.center.y = 1.27+0.22*sin(time*2.3)
	if mode==2:
		c.aim = Vector2(-0.76,0.72)
		c.extension = 0.0
	if mode==BLADE_WORK:
		c.aim = Vector2(-0.16*partner_hand,1.21)
		c.extension = 0.52
		# Keep the offered glove at the same height as the practice line.
		c.hand.y = .034
	if mode==ATTACK:
		# Match the player's zero-based command clock, including tremor.
		c.tick = roundi((time-dt)*240)
		var t := fmod(time,3.5)
		# Start and recover in the player's neutral guard. Lower the point
		# onto the practice line during preparation for each extension.
		var prep := smoothstep(.65,.90,t)*(1.-smoothstep(2.,2.5,t))
		c.aim = Command.GUARD_AIM.lerp(Vector2(.04*partner_hand,1.33),prep)
		# Include withdrawal and hold the result until the next extension.
		var incoming := t>=1.0 and t<2.3
		if incoming and not attacking:
			touch_received = false
			reset_contact()
		if not incoming and not touch_received: blade_loaded = false
		attacking = incoming
		if t>1.0 and t<2.0: c.extension = 1.
		c.lunge = t>=1.21 and t<1.21+dt
		c.move.y = -1 if t>2.0 and t<2.1 else 0
	return c

func reset_contact() -> void:
	blade_distance = -1.
	last_blade_distance = -1.
	blade_time = 0.
	blade_loaded = false
	last_blade_time = -1.
	release_to_hit = 0.
	guard_contact = false

# Count only ticks with actual compressive force. A quiet interval can keep
# the readout visible but never adds time or feeds back into the solver.
func observe(w,collision,received: bool,dt: float) -> void:
	var force: float = collision.normal_force
	if mode>=2 and (mode!=ATTACK or (attacking and not touch_received)):
		if mode!=ATTACK and (force>0 or collision.guard_hit) and time-last_pressure>CONTACT_RESET:
			reset_contact()
		blade_loaded = force>0
		if blade_loaded:
			if blade_distance<0: blade_distance = collision.distance_from_guard
			last_blade_distance = collision.distance_from_guard
			blade_time += dt
			last_blade_time = time
		if blade_loaded or collision.guard_hit: last_pressure = time
		guard_contact = guard_contact or collision.guard_hit
		if mode==ATTACK and received:
			touch_received = true
			if last_blade_time>=0: release_to_hit = time-last_blade_time
	var point_speed: float = w.tip().distance_to(w.old[-1])/dt
	if point_speed>peak_speed or time-speed_time>0.65:
		peak_speed = point_speed
		speed_time = time
	if force>peak_force or time-force_time>0.65:
		peak_force = force
		force_time = time
