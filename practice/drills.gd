extends RefCounted
const Command = preload("res://controllers/command.gd")
const Target = preload("res://practice/target.gd")
const NAMES := ["Precision","Moving target","Mannequin","Attack drill","Free sparring"]
var target := Target.new()
var mode: int
var hits := [0,0]
var time := 0.0
var last := -2.0

func _init(id: int) -> void:
	mode = id
func place(a,b) -> void:
	for body in [a,b]:
		var distance := 0.76 if mode<=1 else (0.92 if mode==2 else 1.48)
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
	if mode==3:
		var t := fmod(time,3.5)
		c.extension = 1.0 if t>1.0 and t<2.0 else 0.18
		c.lunge = t>=1.21 and t<1.21+dt
		c.move.y = -1 if t>2.0 and t<2.1 else 0
	return c
