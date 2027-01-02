extends RefCounted
const Athlete = preload("res://simulation/biomechanics/athlete.gd")
const Weapon = preload("res://simulation/weapons/epee.gd")
const Sweep = preload("res://simulation/collision/blades.gd")
var sweep := Sweep.new()
const CLOTH_FRICTION := 0.35

func surface(part: Array,point: Vector3) -> Vector3:
	if part[0]==part[1]: return part[0]
	return Geometry3D.get_closest_point_to_segment(point,part[0],part[1])

# Use the incident side of the capsule, including contacts that cross the
# centreline in one tick. Only the button can close the scoring circuit.
func acquire(w: Weapon,b: Athlete,dt: float) -> float:
	var load := w.load_contact
	var previous := w.old[-1]
	var motion := w.free_tip-previous
	var first := 2.0
	for i in b.targets.size():
		var part: Array = b.targets[i]
		var radius: float = part[2]+w.cfg.tip_radius
		var near := surface(part,w.free_tip)
		if near.distance_squared_to(w.free_tip)>pow(radius+motion.length(),2): continue
		var hit := sweep.sweep(previous,previous,part[0],part[1],motion,motion,Vector3.ZERO,Vector3.ZERO,radius)
		if not hit or hit.time>=first or hit.normal.is_zero_approx(): continue
		first = hit.time
		load.part = i
		load.fraction = hit.fb
		load.normal = hit.normal
		# The blade's soft axis follows forearm roll and upward set; only a strong
		# upward tip whip (>2.5 cm) bows the belly downward.
		load.plane = w.up
		if w.beam.bend.y > 0.025: load.plane = -load.plane
		# On an oblique hit the surface reaction determines which way
		# the blade bows. A downward thrust must not curl into the hip.
		var outward := hit.normal.slide(w.axis)
		if outward.length()>CLOTH_FRICTION:
			load.plane = outward.normalized()
	if load.part<0: return 0.
	# Use a ramp from zero to the measured force over the part of
	# the tick spent on the surface for a fast impact. At low closing
	# speeds keep the existing quasi-static support.
	var speed := -motion.dot(load.normal)/dt
	return lerpf(1.,.5*(1.-first),smoothstep(.8,2.4,speed))

func clear_path(w: Weapon,b: Athlete) -> bool:
	# A sideways beat can move the free solution past the far surface in
	# one tick. Do not release through a body that still obstructs the line.
	for part in b.targets:
		if sweep.sweep(w.guard,w.free_tip,part[0],part[1],Vector3.ZERO,Vector3.ZERO,
				Vector3.ZERO,Vector3.ZERO,part[2]+w.cfg.tip_radius):
			return false
	return true

func sample(a: Athlete,b: Athlete,dt: float) -> float:
	var w := a.w
	var load := w.load_contact
	var guard := b.w.guard-b.w.axis*0.032
	var earth := w.tip().y<0.004 or w.tip().distance_to(guard)<0.069 or w.tip().distance_to(b.w.tip())<0.008
	# Grounding suppresses the circuit without erasing an existing support.
	var contact_fraction := 1.
	if load.part<0 and not earth: contact_fraction = acquire(w,b,dt)
	if load.part<0:
		return w.button.sample(-1,0,earth,dt)

	var part: Array = b.targets[load.part]
	var on_axis: Vector3 = part[0].lerp(part[1],load.fraction)
	load.anchor = on_axis+load.normal*(part[2]+w.cfg.tip_radius)
	var chord := load.anchor-w.guard
	var depth := (load.anchor-w.free_tip).dot(load.normal)
	# Pressure acts along the button on the final span. In a flick this
	# direction can differ significantly from the angle of the grip.
	var axial := -w.free_tangent.dot(load.normal)
	# A withdrawal unloads the spring. Allow a deliberate lateral disengage
	# when the unrestrained point has left the contact patch.
	var slip := (w.free_tip-load.anchor).slide(load.normal).length()
	var separating := depth<=0 or axial<0.05 or (slip>0.16 and depth<0.03)
	if chord.length()>w.cfg.blade_length or (separating and clear_path(w,b)):
		load.clear()
		w.rebuild_curve()
		return w.button.sample(-1,0,earth,dt)
	# Bound the available button stroke by actual end-on travel. On a
	# whipping tip the last span can drive forward while the guard stays put.
	var stroke := (w.free_tip-load.anchor).dot(w.free_tangent)
	var available := maxf(w.cfg.blade_length-chord.length(),stroke)
	var compression := minf(depth*maxf(0,axial),available)
	var stamp := w.button.sample(compression,1,earth,dt)
	# The normal component across the blade displaces the wrist on a
	# glancing hit. The component along it is carried by the loaded arch.
	var transverse := load.normal.slide(w.axis)
	var sliding := maxf(0,transverse.length()-CLOTH_FRICTION*axial)
	# Integrate the rising reaction only after first impact. A tip that
	# reached a sleeve late in the tick should not rebound a full tick early.
	w.impulse(transverse.normalized()*sliding*clampf(depth*500,0,18)*dt*contact_fraction,1,dt)
	w.contact = maxf(w.contact,w.button.force)
	var limit: float = w.cfg.blade_length-w.cfg.max_shortening
	var excess := sqrt(maxf(0,limit*limit-chord.slide(a.forward).length_squared()))-chord.dot(a.forward)
	# Hysteresis only on release, so tremor cannot repeatedly restart a step.
	load.blocked = excess>=0 or (load.blocked and excess>=-0.0005)
	if load.blocked:
		a.limit_advance(maxf(0,excess))
	load.bend(w.points,w.cfg.blade_length)
	return stamp
