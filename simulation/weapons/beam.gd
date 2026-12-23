extends RefCounted
## Ritz approximation. Integrate the tapered cantilever unit-load shape
## once. The generalized coordinate is tip displacement in the roll frame.
var cfg = preload("res://simulation/default.tres")
var shape := PackedFloat64Array()
var mass := 0.0
var inertia := 0.0
var stiffness := 0.0
var bend := Vector2.ZERO
var velocity := Vector2.ZERO
var participation := 0.0
var n := 24

func compliance(clamp_x: float, load_x: float, read_x: float) -> float:
	var dx := (minf(load_x,read_x)-clamp_x)/128
	var sum := 0.0
	for i in 128:
		var x := clamp_x + (i+0.5)*dx
		var ei: float = cfg.rigidity * pow(1.0-0.75*x/cfg.blade_length,3)
		sum += dx*(load_x-x)*(read_x-x)/ei
	return sum

func _init(count := 0, grip_offset := 0.065) -> void:
	n = count if count else cfg.segments
	var length: float = cfg.blade_length
	stiffness = 1.0/compliance(0,length,length)
	shape.append(0.0)
	mass = cfg.tip_mass
	participation = mass
	inertia = mass*pow(length+grip_offset,2) + 0.002
	for i in range(1,n+1):
		var s := float(i)/n
		var phi := stiffness*compliance(0,length,length*s)
		shape.append(phi)
		var dm: float = cfg.blade_mass*(1.6-1.2*(i-0.5)/n)/n
		inertia += dm*pow(length*(i-0.5)/n+grip_offset,2)
		mass += dm*phi*phi
		participation += dm*phi*s
	participation /= mass

func integrate(dt: float, acceleration: Vector2) -> void:
	var k := Vector2(cfg.anisotropy,1)*stiffness/mass
	var damping: Vector2 = Vector2(sqrt(k.x),sqrt(k.y))*2*cfg.damping
	velocity -= (bend*k + velocity*damping + acceleration*participation)*dt
	velocity = velocity.limit_length(8)
	bend = (bend+velocity*dt).limit_length(0.23)
