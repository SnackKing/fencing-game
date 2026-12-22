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

func solve(body,dt: float) -> void:
	var j: Dictionary = body.joints
	var f: Vector3 = body.forward
	var side: Vector3 = body.lateral
	var span: float = (body.front-body.rear).dot(f)
	var push := smoothstep(.66,1.17,span)*smoothstep(.0,.115,maxf(body.lean,0.))
	var sprint := smoothstep(1.4,3.6,body.velocity.dot(f))
	var reach := maxf(push,sprint)
	drive = lerpf(drive,reach,1.-exp(-dt*(17. if reach>drive else 8.)))
	if not stationary: cycle = fmod(cycle+dt*(1.92+body.load_state.value*.88),TAU)
	breath = sin(cycle)+.16*sin(2.*cycle-.4)
	sway = lerpf(sway,clampf(body.velocity.dot(f)*.45,-1.,1.),1.-exp(-dt*9.))
	# The mask projects ahead of the eyes. Keep the first-person camera
	# at the eye landmark and the contact volume centred on the mask.
	j.mask = j.head+f*(.015+.031*drive)+Vector3.UP*(.003*breath-.011*drive)
	var spread: float = .278+.019*body.w.extension+.018*breath-.042*drive
	var backwards := lerpf(.325+.04*sway,.644,drive)
	var lift: float = lerpf(-.128+.026*breath-.036*sway,.124,drive)
	# The shoulder opens as the leading arm extends. Throw the relaxed
	# trailing arm back during a drive and fold it back in on recovery.
	var turn: float = .038*drive+.016*body.w.extension
	j.free = j.chest-side*(.18-turn*.48)-f*(.083+turn)+Vector3.UP*(.007*breath+.032*drive-.018)
	var length: float = body.cfg.upper_arm+body.cfg.forearm
	var rear := -f*backwards-side*spread+Vector3.UP*lift
	j.off = j.free+rear.limit_length(length-.004)
	var pole := Vector3.DOWN-f*1.07+side*.25
	j.off_elbow = IK.hinge(j.free,j.off,pole,body.cfg.upper_arm,body.cfg.forearm)
	var direction: Vector3 = (j.off-j.off_elbow).normalized()
	var across: Vector3 = direction.cross(Vector3.UP).normalized().rotated(direction,body.hand*lerpf(1.23,.52,drive))
	hand_basis = Basis(across*body.hand,direction,across.cross(direction))
	j.fingers = j.off+hand_basis*Vector3(0.,.042+.04*drive,-.046*(1.-drive))
