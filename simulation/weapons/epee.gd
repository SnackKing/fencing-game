extends RefCounted
const Compression = preload("res://simulation/weapons/compression.gd")
const Beam = preload("res://simulation/weapons/beam.gd")
const TipSwitch = preload("res://simulation/weapons/button.gd")
const Command = preload("res://controllers/command.gd")
var cfg = preload("res://simulation/default.tres")
var beam: Beam
var load_contact: Compression
var free_tip := Vector3.ZERO
var free_tangent := Vector3.FORWARD
var last_aim := Vector2.ZERO
var last_wrist := Vector2.ZERO
var intent_rate := Vector2.ZERO
var button := TipSwitch.new()
var side: float
var handed: float
var french: bool
var grip: float
var extension := Command.GUARD_EXTENSION
var drive := 0.0
var roll := 0.0
var offset := Vector2.ZERO
var angle := Vector2.ZERO
var omega := Vector2.ZERO
var previous_rate := Vector2.ZERO
var palm := Vector3.ZERO
var guard := Vector3.ZERO
var axis := Vector3.FORWARD
var right := Vector3.RIGHT
var up := Vector3.UP
var requested := Vector3.ZERO
var points := PackedVector3Array()
var old := PackedVector3Array()
var recoil := Vector3.ZERO
const HAND_INVERSE_MASS := 0.5 # 1/kg, effective hand and arm mass estimate
var recoil_velocity := Vector3.ZERO
# Estimated angular compliance of the grip under a transverse steel impact.
const GRIP_COMPLIANCE := .30 # rad per N·m·s
const GRIP_RETURN := .125 # s
const BASE_GRIP_LIMIT := .10 # rad, before sustained pressure
var grip_yield := Vector2.ZERO
# Estimate the sustained transverse load in the blade's bending mode.
# Only this estimate saturates. The impact still reaches the hand and steel.
const LOAD_TIME := .040 # s
const LOAD_SAMPLE_LIMIT := 9. # N
const LOAD_ONSET := .40 # N
const LOAD_FULL := 1. # N
var blade_load := Vector2.ZERO
var forte_load := Vector2.ZERO
var forte_moment := Vector2.ZERO # N·m about the socket, filtered like forte_load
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
	load_contact = Compression.new(beam.n)

func tip() -> Vector3:
	return points[beam.n]

func step(c: Command, shoulder: Vector3, fatigue: float, dt: float,raise_hand := 0.,shoulder_dx := 0.) -> void:
	contact = 0
	# Packed arrays alias on assignment. Keep the last solved curve intact for CCD.
	old = points.duplicate()
	var wanted := clampf((c.extension-extension)*26,-c.speed,c.speed)
	drive = move_toward(drive,wanted,dt*24*(1.0-0.1*fatigue))
	if load_contact.blocked: drive = minf(0,drive)
	extension = clampf(extension+drive*dt,0,1)
	# The joint stop absorbs the remaining drive. Otherwise reversing at
	# full reach spends several frames decelerating a stationary hand.
	if extension==0. or extension==1.: drive = 0.
	offset = offset.move_toward(c.hand,dt*1.75)
	# Commands describe pronation and supination relative to the weapon arm.
	roll = move_toward(roll,c.roll*handed,dt*6)
	# A blade impulse changes hand velocity. Apply a critically damped
	# return so a loaded grip yields continuously over successive ticks.
	var decay := exp(-dt*cfg.recoil_rate)
	recoil = (recoil+recoil_velocity*dt)*decay
	recoil_velocity *= decay
	var pressure := smoothstep(LOAD_ONSET,LOAD_FULL,blade_load.length())
	grip_yield *= exp(-dt*(1.-.8*pressure)/GRIP_RETURN)
	# The bent arm carries the hand lower. Keep the same full reach.
	var reach := Vector3(offset.x*side-shoulder_dx,-0.26+extension*0.16+offset.y,-side*(0.3+0.39*extension))
	# An extended arm stays high as the torso drops. Extension and manual
	# hand offsets remain independent of the footwork command.
	reach.y += raise_hand*smoothstep(.3,1.,extension)
	# Preserve lateral guard placement as the elbow straightens. Spend
	# the remaining reach along the piste, still bounded by arm length.
	var radius: float = cfg.upper_arm+cfg.forearm-.003
	if offset.x!=0. and reach.length_squared()>radius*radius:
		var plane := Vector2(reach.y,reach.z).limit_length(sqrt(maxf(0.,radius*radius-reach.x*reach.x)))
		reach = reach.lerp(Vector3(reach.x,plane.x,plane.y),smoothstep(0.,.04,absf(offset.x)))
	palm = shoulder+(reach+recoil).limit_length(radius)
	requested = Vector3(shoulder.x-shoulder_dx+side*(c.aim.x-0.18*handed),c.aim.y,shoulder.z-side*1.56)
	var dir := (requested-palm).normalized()
	var intent := Vector2(atan2(dir.x*side,-dir.z*side),asin(dir.y))+c.wrist
	var t := c.tick/240.0
	intent += Vector2(handed*sin(t*49),cos(t*54))*0.0014*(1+extension+fatigue)
	intent = intent.clamp(Vector2(-1.12,-1.22),Vector2(1.12,1.05))
	# Feed forward rapid changes of the requested line, separately from
	# movement of the shoulder and guard. Slow corrections stay precise.
	if initialized:
		var lever := maxf(0.85,requested.distance_to(palm))
		var delta := (c.aim-last_aim)/lever+c.wrist-last_wrist
		intent_rate = intent_rate.lerp(delta/dt,1-exp(-dt/cfg.wrist_response))
	else:
		# A fresh pose has no preceding horizontal stroke.
		angle = intent
	last_aim = c.aim
	last_wrist = c.wrist
	var follow := smoothstep(1.1,2.8,intent_rate.length())*intent_rate.limit_length(5.0)
	# Brace the wrist under pressure near the hand. Dampen a sudden
	# unloading stroke, leaving the requested line and spring intact.
	var brace := smoothstep(.35,2.,forte_load.length())*smoothstep(0.,.35,drive)
	if brace>0.:
		var normal := forte_load.normalized()
		follow -= normal*maxf(0.,follow.dot(normal))*.90*brace
		follow -= follow.slide(normal)*brace*.85
	# The same force further along the forte has more leverage to turn
	# the wrist. Ease the extra damping as the blade slides onto the bell.
	var damping := 2.+10.*smoothstep(.14,.40,forte_moment.length())
	forte_moment *= exp(-dt/LOAD_TIME)
	forte_load *= exp(-dt/LOAD_TIME)
	var spring := (intent+grip_yield-angle)*(31. if french else 38.)
	# Soften only the return into pressure. Steering around the other
	# blade, active wrist drive and angular damping retain their authority.
	if pressure>0.:
		var load_axis := blade_load.normalized()
		var returning := minf(0.,spring.dot(load_axis))
		spring -= load_axis*returning*.75*pressure
	blade_load *= exp(-dt/LOAD_TIME)
	var torque: Vector2 = spring - omega*(2.1+brace*damping) + follow*cfg.wrist_drive
	var max_torque := 6.8 if french else 8.0
	var alpha := torque.limit_length(max_torque)/beam.inertia
	omega = (omega+alpha*dt).limit_length(8.0)
	angle += omega*dt
	update_frame()
	var speed := (guard-last_base)/dt
	var accel := ((speed-base_speed)/dt).limit_length(55) if initialized else Vector3.ZERO
	last_base = guard
	base_speed = speed if initialized else Vector3.ZERO
	# Include the previous contact impulse and speed limit. Wrist torque
	# balancing a blade load does not by itself accelerate the blade.
	# Limit only the base excitation of the first mode to the wrist's
	# drive range. The full steel impulse already reaches the shaft.
	var net_alpha := ((omega-previous_rate)/dt).limit_length(max_torque/beam.inertia)
	previous_rate = omega
	var inertial := Vector2(accel.dot(right),accel.dot(up)) + net_alpha.rotated(roll)*0.88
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
		if beam.active:
			var diff := beam.profile[i]-beam.profile[i-1]
			dy += right*diff.x+up*diff.y
		points[i] = points[i-1]+(axis*dx+dy).normalized()*dx

	free_tip = tip()
	free_tangent = (free_tip-points[-2]).normalized()
	load_contact.bend(points,cfg.blade_length)

func shape_at(fraction: float) -> float:
	var x := clampf(fraction,0,1)*beam.n
	var i := mini(int(x),beam.n-1)
	return lerpf(beam.shape[i],beam.shape[i+1],x-i)

# Apply the position constraint to the same degrees of freedom that receive
# the impulse. Reconstructing the curve keeps the guard anchored and arc length fixed.
func project_contact(j: Vector3, fraction: float) -> void:
	if load_contact.part>=0 and load_contact.sag>0.0001:
		# A loaded endpoint cannot follow a free-tip correction. Resolve
		# transverse pressure by rotating the arch about its chord instead.
		var chord := (load_contact.anchor-guard).normalized()
		var lateral := chord.cross(load_contact.plane).normalized()
		var lever := load_contact.sag*pow(sin(PI*fraction),2)
		var rotation := clampf(j.dot(lateral)*lever/(beam.mass*pow(load_contact.sag,2)),-0.15,0.15)
		load_contact.plane = load_contact.plane.rotated(chord,rotation)
		load_contact.bend(points,cfg.blade_length)
		return
	var local := Vector2(j.dot(right),j.dot(up))
	angle += local.rotated(-roll)*(grip+cfg.blade_length*fraction)/beam.inertia
	beam.bend += local*shape_at(fraction)/beam.mass
	beam.load_profile(fraction,local*beam.response*beam.response,true)
	update_frame()
	last_base = guard
	rebuild_curve()

func impulse(j: Vector3, fraction: float, dt: float, steel := false) -> void:
	var local := Vector2(j.dot(right),j.dot(up))
	var shape := shape_at(fraction)
	# With the endpoint supported, the target takes the share of an
	# impact proportional to its distance from the hand. Do not excite
	# the free cantilever mode through a pinned point.
	var hand_share := 1.0
	if load_contact.part>=0 and load_contact.shortening>0.006:
		hand_share = 1.0-fraction
	else:
		beam.strike(fraction,shape,local)
	var transverse := local.rotated(-roll)*hand_share
	var angular_impulse: Vector2 = transverse*(grip+cfg.blade_length*fraction)
	omega += angular_impulse/beam.inertia
	if steel:
		# Only continuing pressure in the same direction increases yield.
		# Keep the existing deflection as the limit falls so release is smooth.
		var sustained := blade_load.dot(transverse.normalized())
		var give := smoothstep(LOAD_ONSET,LOAD_FULL,sustained)
		var compliance := GRIP_COMPLIANCE*(1.+3.*give)
		var limit := maxf(grip_yield.length(),BASE_GRIP_LIMIT*(1.+give))
		grip_yield = (grip_yield+angular_impulse*compliance).limit_length(limit)
		# Use the same shape as the flexible beam. A push on the foible
		# loads it more than one at the forte. The bell contributes zero.
		var load_sample := (transverse/dt).limit_length(LOAD_SAMPLE_LIMIT)*(1.-exp(-dt/LOAD_TIME))
		blade_load += load_sample*shape
		if fraction>0.:
			# An established hold carries into extension. A fast thrust
			# that only grazes steel does not instantly brace the wrist.
			var supported := maxf(1.-smoothstep(.1,1.,drive),smoothstep(.35,1.2,forte_load.length()))
			var sample := load_sample*pow(1.-fraction,2)*supported
			forte_load += sample
			forte_moment += sample*fraction*cfg.blade_length
		recoil_velocity += j*hand_share*HAND_INVERSE_MASS
	else:
		recoil += (j*hand_share*0.045).limit_length(0.015)
	contact = maxf(contact,j.length()/dt)
