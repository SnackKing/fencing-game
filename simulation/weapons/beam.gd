extends RefCounted
## Tapered cantilever. The fundamental coordinate carries the free tip.
## The remaining flexibility uses the load location along the blade.
var cfg = preload("res://simulation/default.tres")
var shape := PackedFloat64Array()
var mass := 0.0
var inertia := 0.0
var stiffness := 0.0
var bend := Vector2.ZERO
var velocity := Vector2.ZERO
var participation := 0.0
var n := 24
var residual: Array[PackedFloat64Array] = []
var profile := PackedVector2Array()
var drive := PackedVector2Array()
var pending := Vector2.ZERO
var response := 0.
var active := false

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
	profile.resize(n+1)
	drive.resize(n+1)
	# C(x,y) is symmetric. For y beyond a load at x, the unloaded
	# portion is straight, so interpolate between C(x,x) and C(x,L).
	# Subtract the tip coordinate already included in bend (m/N).
	for i in n+1:
		var row := PackedFloat64Array()
		row.resize(n+1)
		var own := compliance(0,length*i/n,length*i/n)
		for j in range(i,n):
			var full := lerpf(own,shape[i]/stiffness,float(j-i)/(n-i))
			row[j] = full-shape[i]*shape[j]/stiffness
		residual.append(row)
	# Fill the lower triangle after the rows exist.
	for i in n+1:
		for j in i: residual[i][j] = residual[j][i]

func local_weight(f: float) -> float:
	var x := clampf(f,0.,1.)*n
	var i := mini(int(x),n-1)
	var u := x-i
	return lerpf(lerpf(residual[i][i],residual[i][i+1],u),
			lerpf(residual[i+1][i],residual[i+1][i+1],u),u)

func load_profile(f: float,value: Vector2,projection := false) -> void:
	if f<=0. or f>=1. or value.is_zero_approx(): return
	var x := f*n
	var i := int(x)
	var u := x-i
	var scaled := Vector2(value.x/cfg.anisotropy,value.y)
	var dest := profile if projection else drive
	for j in range(1,n):
		dest[j] += scaled*lerpf(residual[i][j],residual[i+1][j],u)
	active = true

func strike(f: float,shape_value: float,j: Vector2) -> void:
	pending += j*shape_value/mass
	load_profile(f,j*response)

func integrate(dt: float, acceleration: Vector2) -> void:
	var k := Vector2(cfg.anisotropy,1)*stiffness/mass
	var damping: Vector2 = Vector2(sqrt(k.x),sqrt(k.y))*2*cfg.damping
	velocity -= (bend*k + velocity*damping + acceleration*participation)*dt
	# Apply external impulses after damping to preserve static compliance.
	velocity = (velocity+pending).limit_length(8)
	pending = Vector2.ZERO
	bend = (bend+velocity*dt).limit_length(0.23)
	# Two damped stages approximate the faster bending modes. Both have
	# unit static gain and relax freely on separation.
	var gain := 1.-exp(-dt/cfg.local_flex_time)
	response = gain/dt
	if active:
		active = false
		for i in range(1,n):
			profile[i] = profile[i].lerp(drive[i],gain)
			drive[i] *= 1.-gain
			if profile[i].length_squared()+drive[i].length_squared()>1e-16: active = true
		if not active:
			profile.fill(Vector2.ZERO)
			drive.fill(Vector2.ZERO)
