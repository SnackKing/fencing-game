extends RefCounted
## Counterbalance follows the planted stance and the drive of the body.
## Use the same landmarks for the target capsules and the displayed arm.
const IK = preload("res://animation/ik.gd")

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
		"sprint": phase = 1.93
		"brake": phase = 2.+u
	# Let the hip and foot turn through the crossover. Fade out if a
	# mechanical stop shortens the attack and forces an early plant.
	var drive_time := smoothstep(0.,.51,phase)*(1.-smoothstep(.71,2.45,phase))
	# Absorb an interrupted launch through the hips as the feet plant.
	flight = move_toward(flight,drive_time,dt*(12. if phase else 2.65))
	turn_foot = move_toward(turn_foot,smoothstep(.08,.48,phase)*(1.-smoothstep(2.5,3.,phase)),dt*20.)
	turn_hips = turn_foot*(1.-smoothstep(1.08,1.98,phase))
	toe_down = move_toward(toe_down,1.16*smoothstep(.13,.52,phase)*(1.-smoothstep(.57,.95,phase)),dt*19.)
	heel = move_toward(heel,.64*smoothstep(.61,1.1,phase)*(1.-smoothstep(1.1,1.84,phase)),dt*17.)
	var push := smoothstep(.11,.5,phase)*(1.-smoothstep(.51,.91,phase))
	drop = .24*depth+.10*smoothstep(.74,1.03,depth)+.035*flight-.068*push

func hip_axis(body) -> Vector3:
	var span: float = (body.front-body.rear).dot(body.forward)
	var square := lunge*(1.-smoothstep(1.31,1.59,span))
	var lead := lerpf(.115,.078,square)
	lead = lerpf(lead,-.075,turn_hips)
	var width := sqrt(.085*.085+.115*.115-lead*lead)
	return body.forward*lead+body.lateral*width

func solve(body,dt: float) -> void:
	var j: Dictionary = body.joints
	var f: Vector3 = body.forward
	var side: Vector3 = body.lateral
	var span: float = (body.front-body.rear).dot(f)
	var push := smoothstep(.66,1.17,span)*smoothstep(.0,.115,maxf(body.lean,0.))
	var sprint := smoothstep(1.4,3.6,body.velocity.dot(f))
	var reach := maxf(maxf(push,sprint),maxf(flight,lunge))
	drive = lerpf(drive,reach,1.-exp(-dt*(17. if reach>drive else 8.)))
	drive = maxf(drive,maxf(flight,lunge))
	if not stationary: cycle = fmod(cycle+dt*(1.92+body.load_state.value*.88),TAU)
	breath = sin(cycle)+.16*sin(2.*cycle-.4)
	sway = lerpf(sway,clampf(body.velocity.dot(f)*.45,-1.,1.),1.-exp(-dt*9.))
	# The mask projects ahead of the eyes. Keep the first-person camera
	# at the eye landmark and the contact volume centred on the mask.
	j.mask = j.head+f*(.015+.031*drive)+Vector3.UP*(.003*breath-.011*drive)
	# Relax the free hand beside the trailing hip in guard. The elbow
	# stays behind the torso until the counterarm opens on the drive.
	var spread: float = lerpf(.105+.019*body.w.extension+.010*breath,.156,drive)
	var running := float(body.phase=="sprint")
	var pump := (1. if body.lead else -1.)*cos(PI*body.elapsed/maxf(.001,body.duration))*running
	var backwards := lerpf(.115+.04*sway,.678,drive)
	backwards -= running*.19+.13*pump
	var lift: float = lerpf(-.443+.016*breath-.036*sway,.056+.157*flight,drive)-running*.18-.07*pump
	# The shoulder opens as the leading arm extends. Throw the relaxed
	# trailing arm back during a drive and fold it back in on recovery.
	var turn: float = .038*drive+.016*body.w.extension
	var shoulder_axis: Vector3 = j.shoulder-j.chest
	j.free = j.chest-shoulder_axis+(side*.48-f)*turn+Vector3.UP*(.007*breath+.032*drive-.018)
	var length: float = body.cfg.upper_arm+body.cfg.forearm
	var rear := -f*backwards-side*spread+Vector3.UP*lift
	j.off = j.free+rear.limit_length(length-.004)
	var pole := Vector3.DOWN-f*1.07+side*.25
	j.off_elbow = IK.hinge(j.free,j.off,pole,body.cfg.upper_arm,body.cfg.forearm)
	var direction: Vector3 = (j.off-j.off_elbow).normalized()
	var across: Vector3 = direction.cross(Vector3.UP).normalized().rotated(direction,body.hand*lerpf(1.23,.52,drive))
	hand_basis = Basis(across*body.hand,direction,across.cross(direction))
	j.fingers = j.off+hand_basis*Vector3(0.,.042+.04*drive,-.046*(1.-drive))
