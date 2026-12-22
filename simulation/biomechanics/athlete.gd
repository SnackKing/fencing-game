extends RefCounted
const Command = preload("res://controllers/command.gd")
const Weapon = preload("res://simulation/weapons/epee.gd")
const IK = preload("res://animation/ik.gd")
var cfg = preload("res://simulation/default.tres")
var load_state := preload("res://simulation/fatigue/load.gd").new()
var balance := preload("res://animation/balance.gd").new()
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
var queued_hop := false
var checking := false
var step_rate := 1.0
var entry_rate := 0.
var exit_rate := 0.
var launch_speed := 0.0
var lean := 0.0
var crouch := 0.0
var weight := 0.5
var joints := {}
# Same order as the scoring capsules assembled in step().
const TARGET_NAMES := [
	"Front thigh","Front shin","Front foot","Rear thigh","Rear shin","Rear foot",
	"Torso","Shoulder","Mask","Weapon arm","Forearm","Free arm","Free forearm","Glove","Free hand"]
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
	checking = false
	step_rate = 1.0
	entry_rate = 0.
	exit_rate = 0.
	elapsed = 0
	duration = seconds*(1+load_state.value*0.08)
	if kind in ["step","hop","cross","run","brake"]:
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
	queued_hop = false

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
	if phase in ["step","hop"]:
		# A short acceleration window leaves time at speed between plants.
		var ramp := minf(u,1.-u)
		var span := .1 if phase=="hop" else .16
		var part := ramp*ramp/(2.*span) if ramp<span else ramp-.5*span
		# Blend the endpoint velocities into the ramp without changing the
		# plant locations or the speed over the middle of the stride.
		var rate := entry_rate if u<.5 else exit_rate
		var offset := part/(1.-span)+rate*ramp*pow(maxf(0.,1.-ramp/.4),2.)
		return offset if u<.5 else 1.-offset
	if phase not in ["cross","run","brake"]: return t
	var start_speed := launch_speed if phase=="cross" else (3.8 if phase=="run" else 3.5)
	var end_speed := 3.8 if phase=="cross" else (3.5 if phase=="run" else 0.0)
	var distance := maxf(0.001,start.distance_to(goal))
	return t+duration/distance*u*(1-u)*(start_speed*(1-u)-end_speed*u)

# Durations in seconds are estimates at 0.36 m. Keep fatigue in begin()
# so that a buffered command pays the same cost as a fresh one.
func step_seconds(c: Command) -> float:
	return (.195 if c.explosive else .264)*sqrt(c.length/.36)

func queue_step(c: Command) -> void:
	if queued_attack: return
	var direction := signf((f1-f0).dot(forward))
	var delta := (forward*c.move.y+Vector3.RIGHT*side*c.move.x)*c.length
	if c.step_press and not delta: delta = forward*c.step_press*c.length
	if phase=="hop" and c.step_press and elapsed<duration*.1 and f0==f1:
		# A direction arriving on the heels of Space can still use the
		# current takeoff while both feet are down.
		f1 = f0+delta*.5
		r1 = r0+delta*.5
		return
	queued_hop = c.bounce
	if phase=="hop" or c.bounce or direction==0:
		# Airborne travel is committed. Save one push-off, latest press wins.
		queued_stride = delta
		stride_time = step_seconds(c)
		return
	var reverse := direction!=c.step_press
	if reverse!=checking:
		queued_stride = Vector3.ZERO
		var remaining := elapsed if checking else duration-elapsed
		if remaining>.024:
			# Check on the support leg. Retrace the same arc without swapping
			# the feet or sliding the grounded shoe. Brake before reversing.
			checking = reverse
			return
		# Already landing. Carry the press across the plant instead.
		queued_stride = delta
		stride_time = step_seconds(c)
		return
	if queued_stride: return
	queued_stride = delta
	var interval := duration-elapsed if checking else elapsed
	var tempo := clampf((interval-.08)/.17,0,1)
	stride_time = minf(step_seconds(c),lerpf(.18,.26,tempo)*sqrt(c.length/.36))
	var faster := minf(duration,stride_time*(1+load_state.value*.08))
	faster = roundf(faster*240.)/240.
	elapsed *= faster/duration
	duration = faster

func push_off(delta: Vector3,seconds: float,bounce: bool,explosive: bool) -> void:
	if bounce:
		var travel := delta*.5
		begin("hop",front+travel,rear+travel,.167 if explosive else .19)
	else:
		begin("step",front+delta,rear+delta,seconds,delta.dot(forward)>=0)
		if delta:
			entry_rate = clampf(velocity.dot(delta)*duration/delta.length_squared(),0.,.88)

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
		var hop := queued_hop
		clear_requests()
		if c.lunge: request = "lunge"
		if c.fleche: request = "fleche"
		if stopped and (request or c.move.y>0): return
		if request=="lunge":
			begin("lunge",front+forward*c.depth,rear,0.32)
		elif request=="fleche":
			cross_over()
		elif (follow or hop) and not c.step_press and not (stopped and follow.dot(forward)>0):
			push_off(follow,stride_time,hop or c.bounce,c.explosive)
		elif c.move or c.bounce:
			var delta := (c.move.y*forward+c.move.x*Vector3.RIGHT*side)*c.length
			push_off(delta,step_seconds(c),c.bounce,c.explosive)
	elif phase in ["step","hop","recover"]:
		# A press lasts one tick. Retain it until the moving foot plants.
		if c.fleche: queued_attack = "fleche"
		elif c.lunge: queued_attack = "lunge"
		if phase in ["step","hop"] and (c.step_press or c.bounce_press): queue_step(c)
		if phase=="step" and not checking:
			if queued_attack=="fleche" and (f1-f0).dot(forward)>0 and elapsed>=duration*0.5:
				cross_over()
	if phase in ["ready","lunged"]: return
	if phase=="step":
		step_rate = move_toward(step_rate,-1. if checking else 1.,dt*30.)
		# Choose whether to brake before entering the final ramp. Releasing
		# the key still stops at this plant, even after committing the push.
		if elapsed<duration*.6 and not checking:
			var next := queued_stride if queued_stride else forward*c.move.y+Vector3.RIGHT*side*c.move.x
			exit_rate = .75 if not queued_attack and next.dot(f1-f0)>0 else 0.
	elapsed += dt*step_rate
	var u := clampf((elapsed+1e-9)/duration,0,1)
	if phase=="lunge" and u<0.45:
		f1 = f0+forward*c.depth
	lift = 0
	if phase=="hop":
		# Short load and landing windows surround a low, ballistic flight.
		var flight := clampf((u-.1)/.8,0.,1.)
		lift = 4.9*pow(.8*duration,2)*flight*(1.-flight)
		front = f0.lerp(f1,flight)+Vector3.UP*lift
		rear = r0.lerp(r1,flight)+Vector3.UP*lift
	else:
		var separate := phase in ["step","brake"]
		var a := u*2 if separate else u
		front = foot(f0,f1,a-1 if separate and not lead else a)
		rear = foot(r0,r1,a-1 if separate and lead else a)
		if phase=="step":
			# Flex the knees as the stance opens under the centre of mass.
			lift = -.017*pow(sin(PI*u),2.)*minf(1.,f0.distance_to(f1)/.36)
	weight = lerpf(0.5,0.68,smoothstep(0,1,u)) if phase=="lunge" else 0.5
	var goal := r1.lerp(f1,0.68 if phase=="lunge" else 0.5)
	center = start.lerp(goal,travel_fraction(u,goal))
	if checking and elapsed<=0.:
		front = f0
		rear = r0
		center = start
		checking = false
		footfall = true
		phase = "ready"
	elif u>=1:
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
	joints = {"hip":pelvis,"chest":chest,"head":chest+Vector3.UP*0.184+forward*0.045,
		"shoulder":shoulder,"elbow":IK.hinge(shoulder,w.palm,lateral*0.42+Vector3.DOWN,cfg.upper_arm,cfg.forearm),"hand":w.palm}
	velocity = (center-before)/dt
	balance.solve(self,dt)
	targets = []
	for i in [1,-1]:
		var key := "f" if i==1 else "b"
		var hip := pelvis+(lateral*0.085+forward*0.115)*float(i)
		var ankle: Vector3 = (front if i==1 else rear)+Vector3.UP*0.08
		var knee := IK.hinge(hip,ankle,forward if i==1 else -lateral,cfg.thigh,cfg.shin)
		var heading := forward if i==1 else -lateral
		# Lift the front toe to clear the piste. Both ankle and foot target
		# rotate back to the resting angle as soon as the foot is planted.
		var flex := smoothstep(.0,.10,ankle.y-.08)*(.235 if i==1 else -.12)
		var instep := heading*.145-Vector3.UP*.03
		var toe := ankle+instep.rotated(Vector3.UP.cross(heading),-flex)
		joints[key+"hip"] = hip
		joints[key+"knee"] = knee
		joints[key+"ankle"] = ankle
		joints[key+"toe"] = toe
		targets.append([hip,knee,0.09])
		targets.append([knee,ankle,0.065])
		targets.append([ankle,toe,0.055])
	for part in [["hip","chest",0.175],["free","shoulder",0.111],["mask","mask",0.142],["shoulder","elbow",0.068],["elbow","hand",0.052],["free","off_elbow",0.068],["off_elbow","off",0.05],["hand","hand",0.061]]:
		targets.append([joints[part[0]],joints[part[1]],part[2]])
	targets.append([joints.off,joints.fingers,.033])
	var effort := velocity.length()*0.36+maxf(0,w.extension-0.65)*2.4+w.omega.length()*0.08
	load_state.step(dt,effort)
