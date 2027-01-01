extends RefCounted
## Counterbalance follows the planted stance and the drive of the body.
## Use the same landmarks for the target capsules and the displayed arm.

var drive := 0.0
var breath := 0.0
var cycle := 0.0
var sway := 0.0
var hand_basis := Basis.IDENTITY
var stationary := false

var lunge := 0.
var flight := 0.
var drop := 0.
var turn_foot := 0.
var turn_hips := 0.
var running := 0.
var trail := 0.
var toe_down := 0.
var heel := 0.

# Timings are estimates. Use the physical foot span to settle a lunge, even
# if blade pressure arrests it early or the fencer chooses a shorter depth.
func attack(body,dt: float) -> void:
	var span: float = (body.front-body.rear).dot(body.forward)
	var depth := maxf(0.,span-body.cfg.stance) if body.phase in ["lunge","lunged","recover"] else 0.
	lunge = smoothstep(0.,.56,depth)
	var u := clampf(body.elapsed/maxf(.001,body.duration),0.,1.)
	var phase := 0.
	match body.phase:
		"cross": phase = u
		"run": phase = 1.+u
		"sprint": phase = 2.
		"brake": phase = 2.+u
	# Keep the head travelling through the catch step instead of pulling
	# it back as soon as the rear foot overtakes the front one.
	var drive_time := smoothstep(0.,.51,phase)*(1.-.54*smoothstep(.65,2.,phase))
	if body.phase=="brake": drive_time *= 1.-smoothstep(0.,1.,u)
	flight = move_toward(flight,drive_time,dt*(12. if body.phase=="cross" else 2.65))
	if body.phase in ["brake","plant"]:
		running = minf(running,1.-smoothstep(.20,1.,u))
	else:
		running = move_toward(running,float(body.phase in ["run","sprint"]),dt*4.6)
	var turn := smoothstep(.08,.48,phase)
	if body.phase=="brake":
		# Turn the back shoe out while it moves, not under a planted knee.
		turn *= 1.-(smoothstep(.64,1.,u) if body.lead else smoothstep(.02,.5,u))
	turn_foot = move_toward(turn_foot,turn,dt*(6. if body.phase=="plant" else 20.))
	var hips := turn_foot
	if body.phase in ["run","sprint"]:
		# The pelvis faces down the piste, rotating toward the advancing thigh.
		hips = lerpf(1.,.60-.21*clampf(span/body.RUN_STEP,-1.,1.),smoothstep(1.,1.72,phase))
	elif not body.sprinting: hips = 0.
	turn_hips = move_toward(turn_hips,hips,dt*(9. if body.sprinting else 3.8))
	var back_pitch := 1.16*smoothstep(.13,.52,phase)*(1.-smoothstep(.57,.95,phase))
	var front_pitch := .64*smoothstep(.61,1.1,phase)*(1.-smoothstep(1.1,1.84,phase))
	if body.phase in ["run","sprint"]:
		# Peel the loaded heel off the strip, then bring the toes through
		# beneath the knee before reaching forward to land.
		var support := .58*smoothstep(.48,1.,u)
		var swing := (.58+.22*sin(PI*u))*(1.-smoothstep(.24,.90,u))
		front_pitch = swing if body.lead else support
		back_pitch = support if body.lead else swing
	toe_down = move_toward(toe_down,back_pitch,dt*15.)
	heel = move_toward(heel,front_pitch,dt*15.)
	var push := smoothstep(.11,.5,phase)*(1.-smoothstep(.51,.91,phase))
	drop = .24*depth+.10*smoothstep(.74,1.03,depth)+.035*flight-.068*push

func hip_reach_axis(body) -> Vector3:
	var span: float = (body.front-body.rear).dot(body.forward)
	var square := lunge*(1.-smoothstep(1.31,1.59,span))
	var lead := lerpf(.115,.078,square)
	lead = lerpf(lead,-.075,turn_hips)
	var width := sqrt(.085*.085+.115*.115-lead*lead)
	return body.forward*lead+body.lateral*width

func hip_axis(body) -> Vector3:
	var span: float = (body.front-body.rear).dot(body.forward)
	var square := lunge*(1.-smoothstep(1.31,1.59,span))
	var base_lead := lerpf(.090,.115,lunge)
	var lead := lerpf(base_lead,.082,square)
	lead = lerpf(lead,-.075,turn_hips)
	var half_hip := lerpf(.100,.143,maxf(lunge,turn_hips))
	var width := sqrt(maxf(.0016,half_hip*half_hip-lead*lead))
	return body.forward*lead+body.lateral*width

func solve(body,dt: float) -> void:
	var j: Dictionary = body.joints
	var f: Vector3 = body.forward
	var side: Vector3 = body.lateral
	var span: float = (body.front-body.rear).dot(f)
	var push := smoothstep(.66,1.17,span)*smoothstep(.0,.115,maxf(body.lean,0.))
	var sprint := smoothstep(1.4,3.6,body.velocity.dot(f))
	var reach := maxf(maxf(push,sprint),maxf(flight,lunge))
	# Ease the mask and shoulder back as the braking foot takes the load.
	if body.recovering_run: reach = flight
	drive = lerpf(drive,reach,1.-exp(-dt*(17. if reach>drive or body.recovering_run else 8.)))
	drive = maxf(drive,maxf(flight,lunge))
	if not stationary: cycle = fmod(cycle+dt*(1.92+body.load_state.value*.88),TAU)
	breath = sin(cycle)+.16*sin(2.*cycle-.4)
	sway = lerpf(sway,clampf(body.velocity.dot(f)*.45,-1.,1.),1.-exp(-dt*9.))
	# The mask projects ahead of the eyes. Keep the first-person camera
	# at the eye landmark and the contact volume centred on the mask.
	j.mask = j.head+f*(.015+.031*drive)+Vector3.UP*(.003*breath-.011*drive)
	# The crossover supplies the first reach. Follow the actual extension
	# with a short lag so a quick feint doesn't whip the free hand around.
	# Only a running stride blends this pose into the shoulder and elbow.
	trail = lerpf(trail,smoothstep(.30,1.,body.w.extension),1.-exp(-dt/.065))
	var reach_back := maxf(lunge,lerpf(flight,.82*trail,smoothstep(0.,1.,running)))
	var counter := clampf(span/body.RUN_STEP,-1.,1.)*running
	var span_vec: Vector3 = -(j.shoulder-j.chest).normalized()*.366
	var profile_yaw: float = .46*(1.-.45*running)+.08*drive+.025*float(body.w.extension)
	span_vec = span_vec.rotated(Vector3.UP,float(body.hand)*profile_yaw)
	j.free = j.shoulder+span_vec+Vector3.UP*(.007*breath+.032*drive-.018)+f*(.015*counter)

	# Rotate both segments in the same plane beside the ribs. Angles are
	# measured back from vertical in radians. A small shoulder swing carries
	# the bent arm as a unit instead of pumping the wrist with each foot.
	var guard_relax := 1.-maxf(reach_back,running)
	var rest := .46+.022*breath-.025*sway
	var swing := lerpf(.17,.04,reach_back)*counter
	var upper := lerpf(lerpf(rest,.74,running),1.68+.17*flight,reach_back)-swing
	var bend := lerpf(lerpf(1.46+.04*breath,1.69,running),.20,reach_back)
	var outward := lerpf(.34+.025*body.w.extension,.23,maxf(reach_back,running))
	var back := -f*cos(outward)-side*sin(outward)
	var down := (Vector3.DOWN-side*(.16+.07*maxf(reach_back,running))).slide(back).normalized()
	var arm := down*cos(upper)+back*sin(upper)
	var fore_plane := down*cos(upper-bend)+back*sin(upper-bend)
	var chest_perp := (-side-arm*(-side).dot(arm)).normalized()
	var plane_perp := (fore_plane-arm*fore_plane.dot(arm)).normalized()
	var psi := .18*guard_relax
	var fore := (arm*cos(bend)+(plane_perp*cos(psi)+chest_perp*sin(psi))*sin(bend)).normalized()
	j.off_elbow = j.free+arm*body.cfg.upper_arm
	j.off = j.off_elbow+fore*body.cfg.forearm

	# The elbow plane remains well defined when the forearm points down.
	# Using world up as the reference there would flip the palm over.
	var plane_n := arm.cross(fore)
	if plane_n.length_squared()<1e-6: plane_n = down.cross(back)
	else: plane_n = -plane_n.normalized()
	var across := plane_n.rotated(fore,body.hand*lerpf(1.12,.64,reach_back))
	hand_basis = Basis(across*body.hand,fore,across.cross(fore))
	var opened := hand_openness(body)
	j.fingers = j.off+hand_basis*Vector3(0.,.042+.04*opened,-.046*(1.-opened))

# Replay and remote poses carry the solved joints even when the local
# running phase is unavailable. The fingers follow the actual arm span.
func hand_openness(body) -> float:
	var span: float = body.joints.off.distance_to(body.joints.free)
	return smoothstep(.74,.98,span/(body.cfg.upper_arm+body.cfg.forearm))
