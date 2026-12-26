extends RefCounted
## Swept span pairs. Each iteration advances to the earliest possible
## closure along the current separating normal.
const Weapon = preload("res://simulation/weapons/epee.gd")
const BELL_RADIUS := .068 # m, effective radius including blade clearance
const BELL_OFFSET := .032 # m behind the socket
# Avoid a singular correction for end-on or fully constrained pairs.
const MIN_MOBILITY := .1 # 1/kg
class Contact:
	var time: float
	var normal: Vector3
	var motion: Vector3
	var location: Vector3
	var gap: float
	var depth: float
	# Local span parameters become whole-blade fractions in first_contact.
	var fa: float
	var fb: float

var sliding := 0.0
var normal_force := 0.0
var location := Vector3.ZERO
var distance_from_guard := -1.0 # arc length on the first blade, for practice feedback
var guard_hit := false
# For positional contact audio. The solver does not consume these readings.
var closing_speed := 0.
var guard_force := 0.
var guard_location := Vector3.ZERO

func bounds(w: Weapon) -> Array[AABB]:
	var boxes: Array[AABB] = []
	for i in range(0,w.beam.n,4):
		var box := AABB(w.old[i],Vector3.ZERO)
		for k in range(i,mini(i+4,w.beam.n)+1):
			box = box.expand(w.old[k]).expand(w.points[k])
		boxes.append(box.grow(0.007))
	return boxes

func sweep(a: Vector3,b: Vector3,c: Vector3,d: Vector3,da: Vector3,db: Vector3,dc: Vector3,dd: Vector3,r: float) -> Contact:
	var t := 0.0
	for iteration in 24:
		var x := a+da*t
		var y := b+db*t
		var z := c+dc*t
		var h := d+dd*t
		# Relative parallel tolerance matters for centimetre-scale spans.
		var ab := y-x
		var cd := h-z
		var offset := x-z
		var aa := ab.length_squared()
		var bb := cd.length_squared()
		var cross := ab.cross(cd)
		var denom := cross.length_squared()
		var u := 0.0
		if denom>1e-10*aa*bb:
			u = clampf(cd.cross(offset).dot(cross)/denom,0,1)
		var v := cd.dot(offset+ab*u)/maxf(bb,1e-15)
		if v<=0 or v>=1:
			v = clampf(v,0,1)
			u = clampf(ab.dot(cd*v-offset)/maxf(aa,1e-15),0,1)
		var delta := offset+ab*u-cd*v
		var gap := delta.length()-r
		if gap<0.00002:
			var hit := Contact.new()
			hit.time = t
			hit.motion = da.lerp(db,u)-dc.lerp(dd,v)
			hit.normal = delta.normalized() if delta.length()>0.00001 else -hit.motion.normalized()
			hit.location = x+ab*u
			hit.fa = u
			hit.fb = v
			hit.gap = gap
			hit.depth = (t-1)*hit.motion.dot(hit.normal)-gap
			return hit
		var normal := delta.normalized()
		var closing := maxf(dc.dot(normal),dd.dot(normal))-minf(da.dot(normal),db.dot(normal))
		if closing<=0 or gap>closing*(1-t): break
		t += gap/closing
	return null

func first_contact(a: Weapon,b: Weapon) -> Contact:
	var boxes := bounds(a)
	var other := bounds(b)
	var best: Contact
	for p in boxes.size():
		for q in other.size():
			if not boxes[p].intersects(other[q]): continue
			for i in range(p*4,mini(p*4+4,a.beam.n)):
				for j in range(q*4,mini(q*4+4,b.beam.n)):
					var r := 0.012-0.0035*(float(i)/a.beam.n+float(j)/b.beam.n)
					var hit := sweep(a.old[i],a.old[i+1],b.old[j],b.old[j+1],a.points[i]-a.old[i],a.points[i+1]-a.old[i+1],b.points[j]-b.old[j],b.points[j+1]-b.old[j+1],r)
					# A separating pair at t=0 must not mask a later strike.
					if not hit or hit.depth <= 0.000005: continue
					if not best or hit.time<best.time or (hit.time==best.time and hit.depth>best.depth):
						best = hit
						best.fa = (i+hit.fa)/a.beam.n
						best.fb = (j+hit.fb)/b.beam.n
	return best

func solve(a: Weapon,b: Weapon,dt: float) -> bool:
	normal_force = 0
	distance_from_guard = -1.
	sliding = 0
	guard_hit = false
	closing_speed = 0.
	guard_force = 0.
	var reach: float = a.cfg.blade_length+b.cfg.blade_length+0.014
	var travel := a.guard.distance_to(a.old[0])+b.guard.distance_to(b.old[0])
	if a.guard.distance_to(b.guard)>reach+travel: return false
	# A sliding blade can load the bell and the forte at the same time.
	# Recheck both constraints after either changes the shape of the blade.
	var first_a := true
	var first_b := true
	var first_blade := true
	# A shallow bow against a target leaves very little travel per arch
	# rotation. Allow more projections if the bell is pressing on it too.
	var supported := a.load_contact.part>=0 or b.load_contact.part>=0
	for iteration in (12 if supported else 5):
		var on_a := solve_guard(b,a,dt,first_a)
		var on_b := solve_guard(a,b,dt,first_b)
		if on_a: first_a = false
		if on_b: first_b = false
		var hit := first_contact(a,b)
		if not hit:
			if on_a or on_b: continue
			break
		var n: Vector3 = hit.normal
		var fa: float = hit.fa
		var fb: float = hit.fb
		var inv_a := normal_inverse_mass(a,fa,n)
		var inv_b := normal_inverse_mass(b,fb,n)
		var inv := inv_a+inv_b
		# Velocity is inferred from the whole tick. Reapplying the impact on
		# each projection would multiply the momentum of a late collision.
		if first_blade:
			first_blade = false
			var speed: Vector3 = hit.motion/dt
			var tangent := speed.slide(n)
			closing_speed = maxf(0.,-speed.dot(n))
			# Only fast impacts rebound. Pressure cancels closing velocity
			# without resisting separation or adding energy from penetration.
			var restitution := .15*smoothstep(.6,2.5,closing_speed)
			var magnitude := minf((1.+restitution)*closing_speed/inv,.45)
			var impulse := n*magnitude-tangent.normalized()*minf(magnitude*a.cfg.friction,tangent.length()/inv)
			a.impulse(impulse,fa,dt,true)
			b.impulse(-impulse,fb,dt,true)
			location = hit.location
			distance_from_guard = fa*a.cfg.blade_length
			normal_force = magnitude/dt
			sliding = tangent.length()
		var mobility := mobility_at(a,fa,n,inv_a)+mobility_at(b,fb,n,inv_b)
		var correction := n*hit.depth/maxf(MIN_MOBILITY,mobility)
		a.project_contact(correction,fa)
		b.project_contact(-correction,fb)
	return normal_force>0 or guard_hit

# Resolve the deepest contact on the continuous blade against the round
# bell. The contact can slide along a span without jumping between nodes.
func solve_guard(w: Weapon,bell: Weapon,dt: float,impact: bool) -> bool:
	var center := bell.guard-bell.axis*BELL_OFFSET
	if w.guard.distance_squared_to(center)>pow(w.cfg.blade_length+BELL_RADIUS,2): return false
	var nearest := BELL_RADIUS*BELL_RADIUS
	var span := -1
	var point := Vector3.ZERO
	for i in w.beam.n:
		var p := Geometry3D.get_closest_point_to_segment(center,w.points[i],w.points[i+1])
		var d := p.distance_squared_to(center)
		if d<nearest:
			span = i
			point = p
			nearest = d
	if span<0: return false
	var depth := BELL_RADIUS-sqrt(nearest)
	if depth<.000005: return false
	var u := w.points[span].distance_to(point)/maxf(.000001,w.points[span].distance_to(w.points[span+1]))
	var fraction := (span+u)/w.beam.n
	var normal := (point-center).normalized()
	var old := w.old[span].lerp(w.old[span+1],u)
	var motion := (point-old)-(bell.guard-bell.old[0])
	if normal.is_zero_approx(): normal = -motion.normalized()
	# Bending and wrist rotation only move the point transverse to the
	# weapon. A near end-on push against the bell has less give.
	var inv_w := normal_inverse_mass(w,fraction,normal)
	var inv_bell := normal_inverse_mass(bell,0.,normal)
	var inv := inv_w+inv_bell
	if impact:
		guard_hit = true
		var magnitude := clampf(-motion.dot(normal)/(dt*inv),0.,.45)
		if magnitude/dt>guard_force:
			guard_force = magnitude/dt
			guard_location = point
		w.impulse(normal*magnitude,fraction,dt,true)
		bell.impulse(-normal*magnitude,0.,dt,true)
	var mobility := mobility_at(w,fraction,normal,inv_w)+mobility_at(bell,0.,normal,inv_bell)
	var correction := normal*depth/maxf(MIN_MOBILITY,mobility)
	w.project_contact(correction,fraction)
	bell.project_contact(-correction,0.)
	return true

func normal_inverse_mass(w: Weapon,f: float,normal: Vector3) -> float:
	var transverse := normal.slide(w.axis).length_squared()
	var local: float = pow(normal.dot(w.right),2)/w.cfg.anisotropy+pow(normal.dot(w.up),2)
	return lerpf(Weapon.HAND_INVERSE_MASS,inverse_mass(w,f),transverse) \
			+local*w.beam.local_weight(f)*w.beam.response*w.beam.response

func inverse_mass(w: Weapon,f: float) -> float:
	return Weapon.HAND_INVERSE_MASS+pow(w.grip+w.cfg.blade_length*f,2)/w.beam.inertia+pow(w.shape_at(f),2)/w.beam.mass

# Projection keeps the hand fixed. When a target supports the tip, the
# arch can only rotate around its chord, as in Weapon.project_contact().
func mobility_at(w: Weapon,f: float,normal: Vector3,unconstrained: float) -> float:
	if w.load_contact.part>=0 and w.load_contact.sag>.0001:
		var chord := (w.load_contact.anchor-w.guard).normalized()
		var lateral := chord.cross(w.load_contact.plane).normalized()
		return pow(normal.dot(lateral)*pow(sin(PI*f),2),2)/w.beam.mass
	return unconstrained-Weapon.HAND_INVERSE_MASS
