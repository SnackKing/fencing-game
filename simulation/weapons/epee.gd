extends RefCounted
const Beam = preload("res://simulation/weapons/beam.gd")
const TipSwitch = preload("res://simulation/weapons/button.gd")
const Command = preload("res://controllers/command.gd")
var cfg = preload("res://simulation/default.tres")
var beam: Beam
var button := TipSwitch.new()
var side: float
var handed: float
var french: bool
var grip: float
var extension := 0.25
var drive := 0.0
var roll := 0.0
var offset := Vector2.ZERO
var angle := Vector2.ZERO
var omega := Vector2.ZERO
var palm := Vector3.ZERO
var guard := Vector3.ZERO
var axis := Vector3.FORWARD
var right := Vector3.RIGHT
var up := Vector3.UP
var requested := Vector3.ZERO
var points := PackedVector3Array()
var old := PackedVector3Array()
var recoil := Vector3.ZERO
var last_base := Vector3.ZERO
var base_speed := Vector3.ZERO
var contact := 0.0
var initialized := false

func _init(facing := 1.0, hand := 1.0, is_french := false, spans := 0) -> void:
	side = facing
	handed = hand
	french = is_french
	grip = 0.115 if french else 0.065
	beam = Beam.new(spans,grip)
	points.resize(beam.n+1)

func tip() -> Vector3:
	return points[beam.n]

func step(c: Command, shoulder: Vector3, fatigue: float, dt: float) -> void:
	contact = 0
	# Packed arrays alias on assignment. Keep the last solved curve intact for CCD.
	old = points.duplicate()
	var wanted := clampf((c.extension-extension)*24,-c.speed,c.speed)
	drive = move_toward(drive,wanted,dt*22*(1.0-0.1*fatigue))
	extension = clampf(extension+drive*dt,0,1)
	offset = offset.move_toward(c.hand,dt*1.75)
	roll = move_toward(roll,c.roll,dt*6)
	recoil *= exp(-dt*16)
	var reach := Vector3(offset.x*side,-0.19+extension*0.09+offset.y,-side*(0.3+0.39*extension))
	palm = shoulder+(reach+recoil).limit_length(cfg.upper_arm+cfg.forearm-0.003)
	requested = Vector3(shoulder.x+side*(c.aim.x-0.18*handed),c.aim.y,shoulder.z-side*1.56)
	var dir := (requested-palm).normalized()
	var intent := Vector2(atan2(dir.x*side,-dir.z*side),asin(dir.y))+c.wrist
	var t := c.tick/240.0
	intent += Vector2(sin(t*49),cos(t*54))*0.0014*(1+extension+fatigue)
	intent = intent.clamp(Vector2(-1.12,-1.22),Vector2(1.12,1.05))
	var torque := (intent-angle)*(31 if french else 38) - omega*2.1
	var alpha := torque.limit_length(6.8 if french else 8.0)/beam.inertia
	omega = (omega+alpha*dt).limit_length(8.0)
	angle += omega*dt
	update_frame()
	var speed := (guard-last_base)/dt
	var accel := ((speed-base_speed)/dt).limit_length(55) if initialized else Vector3.ZERO
	last_base = guard
	base_speed = speed if initialized else Vector3.ZERO
	var inertial := Vector2(accel.dot(right),accel.dot(up)) + alpha.rotated(roll)*0.88
	beam.integrate(dt,inertial)
	rebuild_curve()
	if not initialized:
		old = points.duplicate()
		initialized = true

func update_frame() -> void:
	axis = Vector3(side*sin(angle.x)*cos(angle.y),sin(angle.y),-side*cos(angle.x)*cos(angle.y))
	right = axis.cross(Vector3.UP).normalized().rotated(axis,roll)
	up = right.cross(axis)
	guard = palm+axis*grip

func rebuild_curve() -> void:
	points[0] = guard
	var lateral := right*beam.bend.x+up*beam.bend.y
	var dx: float = cfg.blade_length/beam.n
	for i in range(1,beam.n+1):
		var dy := lateral*(beam.shape[i]-beam.shape[i-1])
		points[i] = points[i-1]+(axis*dx+dy).normalized()*dx

func shape_at(fraction: float) -> float:
	var x := clampf(fraction,0,1)*beam.n
	var i := mini(int(x),beam.n-1)
	return lerpf(beam.shape[i],beam.shape[i+1],x-i)

# Apply the position constraint to the same degrees of freedom that receive
# the impulse. Reconstructing the curve keeps the guard anchored and arc length fixed.
func project_contact(j: Vector3, fraction: float) -> void:
	var local := Vector2(j.dot(right),j.dot(up))
	angle += local.rotated(-roll)*(grip+cfg.blade_length*fraction)/beam.inertia
	beam.bend += local*shape_at(fraction)/beam.mass
	update_frame()
	last_base = guard
	rebuild_curve()

func impulse(j: Vector3, fraction: float, dt: float) -> void:
	var local := Vector2(j.dot(right),j.dot(up))
	beam.velocity += local*shape_at(fraction)/beam.mass
	omega += local.rotated(-roll)*(grip+cfg.blade_length*fraction)/beam.inertia
	recoil += (j*0.045).limit_length(0.015)
	contact = maxf(contact,j.length()/dt)
