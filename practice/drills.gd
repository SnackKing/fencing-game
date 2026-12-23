extends RefCounted
const Command = preload("res://controllers/command.gd")
const Target = preload("res://practice/target.gd")
const ATTACK := 3
const BLADE_WORK := 5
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
		var t := fmod(time,3.5)
		c.aim = Vector2(.04*partner_hand,1.33)
		# Include withdrawal and hold the result until the next extension.
		var incoming := t>=1.0 and t<2.3
		if incoming and not attacking:
			touch_received = false
			blade_distance = -1.
			guard_contact = false
		attacking = incoming
		c.extension = 1.0 if t>1.0 and t<2.0 else 0.18
		c.lunge = t>=1.21 and t<1.21+dt
		c.move.y = -1 if t>2.0 and t<2.1 else 0
	return c

# Sample at physics frequency so a single-tick blade impact remains readable.
func observe(w,collision,received: bool,dt: float) -> void:
	var force: float = collision.normal_force
	if attacking and not touch_received:
		# Freeze at the first touch. A later crossing cannot count as a save.
		if blade_distance<0 and force>0: blade_distance = collision.distance_from_guard
		guard_contact = guard_contact or collision.guard_hit
		touch_received = received
	var point_speed: float = w.tip().distance_to(w.old[-1])/dt
	if point_speed>peak_speed or time-speed_time>0.65:
		peak_speed = point_speed
		speed_time = time
	if force>peak_force or time-force_time>0.65:
		peak_force = force
		force_time = time
