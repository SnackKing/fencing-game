extends RefCounted
const Command = preload("res://controllers/command.gd")
const Weapon = preload("res://simulation/weapons/epee.gd")
const IK = preload("res://animation/ik.gd")
# Estimated run-out after the explosive crossover and catch step.
const RUN_STEP := .71
const RUN_TIME := .2
const TOE_CLEARANCE := .045
const RUN_DECELERATION := 8. # m/s² while checking a running stride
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
var stop_requested := false
var brake_time := 0.
var sprinting: bool:
	get: return phase in ["cross","run","sprint"]
var recovering_run: bool:
	get: return phase in ["brake","settle"] or (phase=="plant" and stop_requested)
var launch_speed := 0.0
var lunge_depth := 0.0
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
	brake_time = 0.
	checking = false
	step_rate = 1.0
	entry_rate = 0.
	exit_rate = 0.
	elapsed = 0
	duration = seconds*(1+load_state.value*0.08)
	if kind in ["step","hop","cross","run","sprint","brake","settle"]:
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
	stop_requested = false
	launch_speed = clampf(velocity.dot(forward),0,3.0)
	var landing := front-stride+forward*1.32
	var travel := (landing-rear).dot(forward)
	begin("cross",front,landing,0.26*sqrt(travel/1.32),false)

# A completed plant determines which foot is free. A run continues until a
# live command or the scoring/referee layer asks for a stop.
func stop_attack() -> void:
	if sprinting: stop_requested = true

func next_plant(c: Command) -> void:
	var shift := Vector3.RIGHT*side*clampf(c.move.x,-1.,1.) * (.145 if phase=="cross" else .20)
	if phase=="cross" and not stop_requested:
		begin("run",rear+stride+shift,rear,.146)
	elif stop_requested:
		# The rear foot can plant first. Gather the weapon-side leg on
		# the braking step rather than waiting for another full stride.
		var speed := clampf(velocity.dot(forward),1.7,3.8)
		var seconds := lerpf(.22,.26,smoothstep(2.,3.5,speed))
		var travel := forward*(.5*seconds*speed)
		var stop := center+travel
		launch_speed = speed
		# Keep the last landing down. The trailing foot takes the first
		# braking step, whichever leg led at the stop request.
		begin("brake",stop+stride*.5,stop-stride*.5,seconds,not lead)
		stop_requested = false
	else:
		var support := front if lead else rear
		var landing := support+forward*RUN_STEP+lateral*(-.17 if lead else .17)+shift
		if lead: begin("sprint",front,landing,RUN_TIME,false)
		else: begin("sprint",landing,rear,RUN_TIME,true)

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
	if phase=="sprint": return u
	if phase not in ["cross","run","brake"]: return t
	var start_speed := 3.8 if phase=="run" else launch_speed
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
	# A queued launch can be cancelled before the support foot lands.
	if queued_attack=="fleche" and not c.fleche_held: queued_attack = ""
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
			lunge_depth = c.depth
			begin("lunge",front+forward*lunge_depth,rear,0.32)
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
	# Sample after launch so even a press and release between ticks gives
	# one committed crossover and a recovery, never an unattended run.
	if sprinting and not c.fleche_held: stop_attack()
	if phase in ["ready","lunged"]: return
	if phase=="step":
		step_rate = move_toward(step_rate,-1. if checking else 1.,dt*30.)
		# Choose whether to brake before entering the final ramp. Releasing
		# the key still stops at this plant, even after committing the push.
		if elapsed<duration*.6 and not checking:
			var next := queued_stride if queued_stride else forward*c.move.y+Vector3.RIGHT*side*c.move.x
			exit_rate = .75 if not queued_attack and next.dot(f1-f0)>0 else 0.
	elapsed += dt*step_rate
	# A restored float32 time can undershoot a whole-tick landing by a
	# few nanoseconds. Never add a stationary tick before the next plant.
	var u := 1. if absf(elapsed-duration)<1e-7 else clampf((elapsed+1e-9)/duration,0,1)
	if phase=="lunge":
		if u<.45: lunge_depth = c.depth
		# An adjustment during takeoff changes the landing gradually.
		f1 = f1.move_toward(f0+forward*lunge_depth,dt*3.65)
	var planting := recovering_run and phase!="settle"
	if not recovering_run: lift = 0.
	if phase=="hop":
		# Short load and landing windows surround a low, ballistic flight.
		var flight := clampf((u-.1)/.8,0.,1.)
		lift = 4.9*pow(.8*duration,2)*flight*(1.-flight)
		front = f0.lerp(f1,flight)+Vector3.UP*lift
		rear = r0.lerp(r1,flight)+Vector3.UP*lift
	else:
		var first := u
		var second := u
		if phase=="step" or planting:
			# A crossover needs more time to bring the weapon leg through
			# than a short gathering step from a front-foot landing.
			var split := .64 if phase=="brake" and lead else .5
			first = u/split
			second = (u-split)/(1.-split)
		front = foot(f0,f1,first if lead else second)
		rear = foot(r0,r1,second if lead else first)
		if phase=="cross":
			# Push off behind the pelvis before swinging through. Give the
			# heel clearance while the back foot turns into a running step.
			rear = r0.lerp(r1,smoothstep(.402,1.,u))
			rear -= forward*.147*smoothstep(.11,.45,u)*(1.-smoothstep(.47,.83,u))
			rear.y += .225*smoothstep(.09,.55,u)*(1.-smoothstep(.67,1.,u))
			# The lead shoe rolls off the strip just before the rear foot
			# lands. Carry that height into the catch rather than replanting.
			front.y += TOE_CLEARANCE*smoothstep(.71,1.,u)
		elif phase in ["run","sprint"]:
			var swing := sin(PI*u)
			# Fold the heel behind the knee before swinging the shin forward.
			# Release reduces the swing as the fencer loads the braking leg.
			var fold := swing*(1.+.64*cos(PI*u))*(1.-.5*smoothstep(0.,.13,brake_time))
			var recovery := (Vector3.UP*.108-forward*.060)*fold
			var takeoff := Vector3.UP*TOE_CLEARANCE*smoothstep(.78,1.,u)
			front += recovery if lead else takeoff
			rear += takeoff if lead else recovery
			# Rise over the support leg, compress on landing. The catch
			# step eases out of the low attack into the running rhythm.
			lift = .057+.021*cos(TAU*(u+.09))
			if phase=="run": lift *= smoothstep(.0,.96,u)
		elif planting:
			var sink := -.058*smoothstep(.0,.84,u)
			lift = move_toward(lift,sink,dt*.84)
		elif phase=="settle":
			lift = move_toward(lift,-.058*(1.-smoothstep(.0,.94,u)),dt*.48)
		elif phase=="lunge":
			# Lead with the heel. The rear foot stays fixed throughout.
			front = f0.lerp(f1,smoothstep(.02,.97,u))
			front.y += .086*sin(PI*pow(u,.84))
		elif phase=="step":
			# Flex the knees as the stance opens under the centre of mass.
			lift = -.017*pow(sin(PI*u),2.)*minf(1.,f0.distance_to(f1)/.36)
	var goal := (f1+r1)*.5
	weight = .5
	if phase=="lunge":
		# Limit the additional forward transfer on a long lunge. Driving a
		# fixed percentage of the span can pull the pelvis past leg reach.
		var shift := minf(.16,.21*(f1-f0).dot(forward))
		goal += forward*shift
		weight += shift/(f1-r1).dot(forward)*smoothstep(0.,1.,u)
	elif phase=="cross":
		goal += forward*.14
	elif phase=="sprint":
		# Keep the pelvis the same distance behind each arriving foot.
		goal += forward*(RUN_STEP-cfg.stance)*.5
	center = start.lerp(goal,travel_fraction(u,goal))
	if stop_requested and (phase in ["run","sprint"] or (phase=="cross" and u>.5)):
		# Check the stride immediately under load. Shorten the swing and
		# the pelvis travel together, keeping the supporting shoe planted.
		brake_time += dt
		var shortening := forward*(.5*RUN_DECELERATION*brake_time*brake_time)
		center -= shortening
		if lead: front -= shortening
		else: rear -= shortening
	if checking and elapsed<=0.:
		front = f0
		rear = r0
		center = start
		checking = false
		footfall = true
		phase = "ready"
	elif u>=1:
		footfall = true
		if phase in ["run","sprint"]:
			# Keep the shortened landing and carry the released toe into the next swing.
			front.y = 0. if lead else TOE_CLEARANCE
			rear.y = TOE_CLEARANCE if lead else 0.
		elif phase=="cross":
			rear.y = 0.
		else:
			front = f1
			rear = r1
		match phase:
			"lunge": phase = "lunged"
			"cross","run","sprint": next_plant(c)
			"brake": begin("settle",front,rear,.35+.018*launch_speed)
			"plant":
				if stop_requested:
					stop_requested = false
					begin("settle",front,rear,.51)
				else: phase = "ready"
			"settle":
				phase = "ready"
				footfall = false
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
	elif sprinting or phase=="brake":
		# At a hard stop the torso cannot advance. Land the airborne shoe
		# first and collect the other foot under the stationary pelvis.
		begin("plant",center+stride*.5,center-stride*.5,.27,front.y>=rear.y)
		stop_requested = true
	elif phase not in ["ready","lunged","plant","settle"] and (f1+r1-2*center).dot(forward)>0:
		begin("plant",center+stride*.5,center-stride*.5,.16)
		stop_requested = false

func step(c: Command,dt: float) -> void:
	var before := center
	walk(c,dt)

	balance.attack(self,dt)
	var natural_lean := .226*balance.lunge+.445*balance.flight
	var inclination := clampf(c.lean*.25+natural_lean,-.25,.482)
	var lean_rate := 4.1 if phase=="cross" else (1.24 if phase in ["run","sprint"] else 1.9)
	lean = move_toward(lean,inclination,dt*lean_rate)
	crouch = move_toward(crouch,0.31 if c.duck else 0.0,dt*1.8)
	var hips_reach := balance.hip_reach_axis(self)
	var hips := balance.hip_axis(self)
	var pelvis := center+Vector3.UP*(.855+lift-crouch-balance.drop)
	if phase=="cross" and rear.y>0.:
		# After an advance the push-off can start with a wider stance.
		# Let the airborne leg swing through as it reaches extension.
		var back := pelvis-hips_reach-(rear+Vector3.UP*.08)
		var reach: float = cfg.thigh+cfg.shin-.009
		var available := sqrt(maxf(.0,reach*reach-back.slide(forward).length_squared()))
		var excess := back.dot(forward)-available
		if excess>-.04:
			rear += forward*(excess if excess>.04 else pow(excess+.04,2.)/.16)
	for i in [1,-1]:
		var ankle: Vector3 = (front if i==1 else rear)+Vector3.UP*.08
		var hip := center+hips_reach*float(i)
		var span := (ankle-hip).slide(Vector3.UP)
		var limit: float = cfg.thigh+cfg.shin-0.005
		if span.length()>limit-.07:
			center += span-span.limit_length(limit-.07)
			pelvis.x = center.x
			pelvis.z = center.z
		pelvis.y = minf(pelvis.y,ankle.y+sqrt(maxf(0.1,limit*limit-span.length_squared())))
	var trunk: float = cfg.shoulder_height-.855
	var chest := pelvis+Vector3.UP*sqrt(trunk*trunk-lean*lean)+forward*lean
	var run_blend := .6*balance.turn_hips+.4*balance.running
	var profile := 1.-maxf(balance.lunge,run_blend)
	var foot_profile := 1.-balance.turn_foot
	var hip_center := pelvis+(lateral*.024-forward*.008)*profile+Vector3.UP*(.047*(1.-balance.lunge))
	for i in [1,-1]:
		var ankle_lat := (-.012*profile) if i==1 else (.125*foot_profile)
		var ankle: Vector3 = (front if i==1 else rear)+Vector3.UP*.08+lateral*ankle_lat
		var span := (ankle-(hip_center+hips*float(i))).slide(Vector3.UP)
		var limit: float = cfg.thigh+cfg.shin-0.005
		hip_center.y = minf(hip_center.y,ankle.y+sqrt(maxf(0.1,limit*limit-span.length_squared())))
	# Let the shoulder follow a cross-body reach as the elbow opens.
	# Rotate around the chest using the last solved arm pose, never the
	# target or the opponent. The guard and aim stay in the body frame.
	var across := smoothstep(0.,.32,-w.offset.x*hand)
	var shoulder_turn := .24*across*smoothstep(.5,1.,w.extension)
	var shoulder := chest+(lateral*.18+forward*.083).rotated(Vector3.UP,hand*shoulder_turn)
	var attack := maxf(balance.lunge,balance.flight)
	var raise_hand := minf(.30,maxf(0.,cfg.shoulder_height-shoulder.y))*attack
	w.step(c,shoulder,load_state.value,dt,raise_hand,shoulder.x-chest.x-lateral.x*.18)
	# As the raised arm turns palm down the elbow opens to the side.
	# The same hinge locates the visible sleeve and the scoring capsules.
	var raised := smoothstep(0.,.16,w.palm.y-shoulder.y)
	var turn := raised*smoothstep(.3,1.35,-w.roll*hand)
	var pole := (lateral*.42+Vector3.DOWN).lerp(lateral+Vector3.UP*.4,turn)
	var head_shift := forward*(.006*profile)
	joints = {"hip":hip_center,"torso_base":pelvis,"chest":chest,"head":chest+head_shift+Vector3.UP*(.184-.032*balance.flight)+forward*(.045+.086*balance.flight),
		"shoulder":shoulder,"elbow":IK.hinge(shoulder,w.palm,pole,cfg.upper_arm,cfg.forearm),"hand":w.palm}
	velocity = (center-before)/dt
	balance.solve(self,dt)
	for i in [1,-1]:
		var key := "f" if i==1 else "b"
		var hip := hip_center+hips*float(i)
		var ankle_lat := (-.012*profile) if i==1 else (.125*foot_profile)
		var ankle: Vector3 = (front if i==1 else rear)+Vector3.UP*.08+lateral*ankle_lat
		var rear_knee_dir := (-lateral*.84+forward*.54).normalized()
		var rear_foot_dir := (-lateral*.992+forward*.125).normalized()
		var knee_heading := forward if i==1 else rear_knee_dir.lerp(forward,balance.turn_foot).normalized()
		var heading := forward if i==1 else rear_foot_dir.lerp(forward,balance.turn_foot).normalized()
		var roll: float = balance.heel if i==1 else balance.toe_down
		# Roll over the ball of the supporting foot before leaving the ground.
		if roll>0. and (i==1 or balance.running>0.):
			var pivot := forward*.20-Vector3.UP*.08
			ankle += pivot-pivot.rotated(Vector3.UP.cross(forward),roll)
		var knee := IK.hinge(hip,ankle,knee_heading,cfg.thigh,cfg.shin)
		# Lift the front toe to clear the piste. Both ankle and foot target
		# rotate back to the resting angle as soon as the foot is planted.
		var flex := smoothstep(.0,.10,ankle.y-.08)*(.235 if i==1 else -.12)*(1.-balance.turn_foot)-roll
		var instep := heading*.145-Vector3.UP*.03
		var toe := ankle+instep.rotated(Vector3.UP.cross(heading),-flex)
		joints[key+"hip"] = hip
		joints[key+"knee"] = knee
		joints[key+"ankle"] = ankle
		joints[key+"toe"] = toe
	build_targets()
	var effort := velocity.length()*0.36+maxf(0,w.extension-0.65)*2.4+w.omega.length()*0.08
	load_state.step(dt,effort)

# The same capsule layout is used for predicted contacts with a received pose.
func build_targets() -> void:
	targets = []
	for key in ["f","b"]:
		targets.append([joints[key+"hip"],joints[key+"knee"],0.09])
		targets.append([joints[key+"knee"],joints[key+"ankle"],0.065])
		targets.append([joints[key+"ankle"],joints[key+"toe"],0.055])
	targets.append([joints.get("torso_base",joints.hip),joints.chest,0.175])
	for part in [["free","shoulder",0.111],["mask","mask",0.142],["shoulder","elbow",0.068],["elbow","hand",0.052],["free","off_elbow",0.068],["off_elbow","off",0.05],["hand","hand",0.061]]:
		targets.append([joints[part[0]],joints[part[1]],part[2]])
	targets.append([joints.off,joints.fingers,.033])
