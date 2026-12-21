extends RefCounted
const Command = preload("res://controllers/command.gd")
const Weapon = preload("res://simulation/weapons/epee.gd")
const IK = preload("res://animation/ik.gd")
var cfg = preload("res://simulation/default.tres")
var load_state := preload("res://simulation/fatigue/load.gd").new()
var w: Weapon
var side: float
var hand: float
var front: Vector3
var rear: Vector3
var center: Vector3
var velocity := Vector3.ZERO
var forward: Vector3
var lateral: Vector3
var phase := "ready"
var start := Vector3.ZERO
var origin := Vector3.ZERO
var f0: Vector3
var r0: Vector3
var f1: Vector3
var r1: Vector3
var elapsed := 0.0
var duration := 0.0
var lead := true
var queued_attack := ""
var queued_stride := Vector3.ZERO
var stride_time := 0.0
var launch_speed := 0.0
var lean := 0.0
var crouch := 0.0
var weight := 0.5
var joints := {}
var targets := []
var footfall := false
var lift := 0.0
var stride: Vector3
var stopped: bool:
	get: return w.load_contact.blocked

func _init(facing := 1.0, handed := 1.0, french := false) -> void:
	side = facing
	hand = handed
	forward = Vector3.FORWARD*side
	lateral = Vector3.RIGHT*side*hand
	stride = forward*cfg.stance+lateral*0.17
	front = -forward*2.13+lateral*0.085
	rear = front-stride
	center = (front+rear)/2
	origin = center
	w = Weapon.new(side,hand,french)
	step(Command.new(),1.0/240)

func begin(kind: String,f: Vector3,r: Vector3,seconds: float,first := true) -> void:
	phase = kind
	elapsed = 0
	duration = seconds*(1+load_state.value*0.08)
	if kind in ["cross","run","brake"]:
		# End on a whole tick to avoid a nearly stationary fractional plant.
		duration = roundf(duration*240)/240
	start = center
	f0 = front
	r0 = rear
	f1 = f
	r1 = r
	lead = first

func foot(a: Vector3,b: Vector3,u: float) -> Vector3:
	u = clampf(u,0,1)
	return a.lerp(b,smoothstep(0,1,u))+Vector3.UP*sin(PI*u)*minf(0.105,a.distance_to(b)*0.16)

func clear_requests() -> void:
	queued_attack = ""
	queued_stride = Vector3.ZERO

func cross_over() -> void:
	# As soon as the leading foot lands, the rear leg can drive through.
	clear_requests()
	launch_speed = clampf(velocity.dot(forward),0,3.0)
	var landing := front-stride+forward*1.32
	var travel := (landing-rear).dot(forward)
	begin("cross",front,landing,0.225*sqrt(travel/1.32),false)

func travel_fraction(u: float,goal: Vector3) -> float:
	# Cubic Hermite travel with continuous velocity through both footfalls.
	var t := smoothstep(0,1,u)
	if phase not in ["cross","run","brake"]: return t
	var start_speed := launch_speed if phase=="cross" else (3.8 if phase=="run" else 3.5)
	var end_speed := 3.8 if phase=="cross" else (3.5 if phase=="run" else 0.0)
	var distance := maxf(0.001,start.distance_to(goal))
	return t+duration/distance*u*(1-u)*(start_speed*(1-u)-end_speed*u)

func queue_step(c: Command) -> void:
	# A second distinct press sets the cadence while the first stride
	# is in progress. Retiming preserves the current foot positions.
	var direction := signf((f1-f0).dot(forward))
	if direction!=c.step_press:
		queued_stride = Vector3.ZERO
		return
	if queued_stride or queued_attack: return
	queued_stride = forward*direction*c.length
	var tempo := clampf((elapsed-0.08)/0.24,0,1)
	var seconds := lerpf(0.19,0.32,tempo)
	if c.explosive: seconds = minf(seconds,0.23)
	stride_time = seconds*sqrt(c.length/0.36)
	var faster := minf(duration,stride_time*(1+load_state.value*0.08))
	elapsed *= faster/duration
	duration = faster

func walk(c: Command,dt: float) -> void:
	footfall = false
	if phase=="lunged":
		if c.move.y<0: begin("recover",rear+stride,rear,0.45)
		elif (c.move.y>0 or c.fleche) and not stopped:
			begin("recover",front,front-stride,0.26 if c.fleche else 0.42,false)
			if c.fleche: queued_attack = "fleche"
	elif phase=="ready":
		origin = center
		var request := queued_attack
		var follow := queued_stride
		clear_requests()
		if c.lunge: request = "lunge"
		if c.fleche: request = "fleche"
		if stopped and (request or c.move.y>0): return
		if request=="lunge":
			begin("lunge",front+forward*c.depth,rear,0.32)
		elif request=="fleche":
			cross_over()
		elif follow and not (stopped and follow.dot(forward)>0) and c.move.y*follow.dot(forward)>=0:
			begin("step",front+follow,rear+follow,stride_time,follow.dot(forward)>0)
		elif c.move or c.bounce:
			var delta := (c.move.y*forward+c.move.x*Vector3.RIGHT*side)*c.length
			begin("hop" if c.bounce else "step",front+delta,rear+delta,(0.23 if c.explosive else 0.355)*sqrt(c.length/0.36),c.move.y>=0)
	elif phase in ["step","hop","recover"]:
		# A press lasts one tick. Retain it until the moving foot plants.
		if c.fleche: queued_attack = "fleche"
		elif c.lunge and lead: queued_attack = "lunge"
		if phase=="step":
			if c.step_press: queue_step(c)
			if queued_attack=="fleche" and (f1-f0).dot(forward)>0 and elapsed>=duration*0.5:
				cross_over()
	if phase in ["ready","lunged"]: return
	elapsed += dt
	var u := minf(1,(elapsed+1e-9)/duration)
	if phase=="lunge" and u<0.45:
		f1 = f0+forward*c.depth
	var separate := phase in ["step","brake"]
	var a := u*2 if separate else u
	front = foot(f0,f1,a-1 if separate and not lead else a)
	rear = foot(r0,r1,a-1 if separate and lead else a)
	lift = 0
	if phase=="hop":
		lift = 0.054*sin(PI*u)
		front.y = lift
		rear.y = lift
	weight = lerpf(0.5,0.68,smoothstep(0,1,u)) if phase=="lunge" else 0.5
	var goal := r1.lerp(f1,0.68 if phase=="lunge" else 0.5)
	center = start.lerp(goal,travel_fraction(u,goal))
	if u>=1:
		footfall = true
		front = f1
		rear = r1
		match phase:
			"lunge": phase = "lunged"
			"cross": begin("run",rear+stride,rear,0.18)
			"run": begin("brake",front+forward*0.43,rear+forward*0.43,0.22)
			_: phase = "ready"

# Arrest a closing step at the blade's mechanical stop. The feet finish
# planting around the stopped pelvis instead of resuming a stale stride.
func limit_advance(amount: float) -> void:
	clear_requests()
	if amount>0:
		var correction := -forward*amount
		center += correction
		front += correction
		rear += correction
		start += correction
		f0 += correction
		r0 += correction
		f1 += correction
		r1 += correction
		for name in joints: joints[name] += correction
		for capsule in targets:
			capsule[0] += correction
			capsule[1] += correction
		w.palm += correction
		w.guard += correction
		w.points[0] = w.guard
		w.last_base += correction
		w.requested += correction
		w.free_tip += correction
		velocity = velocity.slide(forward)
	if phase=="lunge":
		phase = "lunged"
		front.y = 0
	elif phase not in ["ready","lunged","plant"] and (f1+r1-2*center).dot(forward)>0:
		begin("plant",center+stride*0.5,center-stride*0.5,0.16)

func step(c: Command,dt: float) -> void:
	var before := center
	walk(c,dt)

	var natural_lean := 0.14 if phase in ["lunge","lunged","run"] else 0.0
	if phase=="cross": natural_lean = 0.19
	lean = move_toward(lean,c.lean*0.25+natural_lean,dt*1.9)
	crouch = move_toward(crouch,0.31 if c.duck else 0.0,dt*1.8)
	var pelvis := center+Vector3.UP*(0.855+lift-crouch)
	for i in [1,-1]:
		var ankle: Vector3 = (front if i==1 else rear)+Vector3.UP*0.08
		var hip := center+(lateral*0.085+forward*0.115)*float(i)
		var span := (ankle-hip).slide(Vector3.UP)
		var limit: float = cfg.thigh+cfg.shin-0.005
		if span.length()>limit-0.13:
			center += span-span.limit_length(limit-0.13)
			pelvis.x = center.x
			pelvis.z = center.z
		pelvis.y = minf(pelvis.y,ankle.y+sqrt(maxf(0.1,limit*limit-span.length_squared())))
	var chest: Vector3 = pelvis+Vector3.UP*(cfg.shoulder_height-0.855-lean*lean)+forward*lean
	var shoulder := chest+lateral*0.18+forward*0.083
	w.step(c,shoulder,load_state.value,dt)
	var free := chest-lateral*0.18-forward*0.083
	var off := free-forward*0.39-lateral*0.16-Vector3.UP*0.21
	joints = {"hip":pelvis,"chest":chest,"head":chest+Vector3.UP*0.184+forward*0.045,
		"shoulder":shoulder,"elbow":IK.hinge(shoulder,w.palm,lateral*0.42+Vector3.DOWN,cfg.upper_arm,cfg.forearm),"hand":w.palm,
		"free":free,"off_elbow":IK.hinge(free,off,-lateral+Vector3.DOWN,cfg.upper_arm,cfg.forearm),"off":off}
	targets = []
	for i in [1,-1]:
		var key := "f" if i==1 else "b"
		var hip := pelvis+(lateral*0.085+forward*0.115)*float(i)
		var ankle: Vector3 = (front if i==1 else rear)+Vector3.UP*0.08
		var knee := IK.hinge(hip,ankle,forward if i==1 else -lateral,cfg.thigh,cfg.shin)
		var toe := ankle+(forward if i==1 else -lateral)*0.145-Vector3.UP*0.03
		joints[key+"hip"] = hip
		joints[key+"knee"] = knee
		joints[key+"ankle"] = ankle
		joints[key+"toe"] = toe
		targets.append([hip,knee,0.09])
		targets.append([knee,ankle,0.065])
		targets.append([ankle,toe,0.055])
	for part in [["hip","chest",0.175],["free","shoulder",0.111],["head","head",0.142],["shoulder","elbow",0.068],["elbow","hand",0.052],["free","off_elbow",0.068],["off_elbow","off",0.05],["hand","hand",0.061]]:
		targets.append([joints[part[0]],joints[part[1]],part[2]])
	velocity = (center-before)/dt
	var effort := velocity.length()*0.36+maxf(0,w.extension-0.65)*2.4+w.omega.length()*0.08
	load_state.step(dt,effort)
