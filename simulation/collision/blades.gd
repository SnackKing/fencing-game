extends RefCounted
## Swept span pairs. Each iteration advances to the earliest possible
## closure along the current separating normal.
const Weapon = preload("res://simulation/weapons/epee.gd")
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
	for w in [a,b]:
		var opponent := b if w==a else a
		var center := opponent.guard-opponent.axis*0.032
		for i in w.beam.n:
			var pos := Geometry3D.get_closest_point_to_segment(center,w.points[i],w.points[i+1])
			if pos.distance_squared_to(center)>0.0045: continue
			guard_hit = true
			var j := (pos-center).normalized()*minf(0.18,(0.068-pos.distance_to(center))*8)
			if j.length()/dt>guard_force:
				guard_force = j.length()/dt
				guard_location = pos
			w.impulse(j,float(i+1)/w.beam.n,dt)
			opponent.impulse(-j,0,dt)
			break
	# Re-sweep after projection so sliding across a span boundary does not
	# discard another crossing. Only the residual closing motion is corrected.
	for iteration in 4:
		var hit := first_contact(a,b)
		if not hit: break
		var n: Vector3 = hit.normal
		var fa: float = hit.fa
		var fb: float = hit.fb
		var inv := inverse_mass(a,fa)+inverse_mass(b,fb)
		# Velocity is inferred from the whole tick. Reapplying the impact on
		# each projection would multiply the momentum of a late collision.
		if iteration==0:
			var speed: Vector3 = hit.motion/dt
			var tangent := speed.slide(n)
			var magnitude := clampf((-1.15*speed.dot(n)-0.4*minf(0,hit.gap)/dt)/inv,0,0.45)
			var impulse := n*magnitude-tangent.normalized()*minf(magnitude*a.cfg.friction,tangent.length()/inv)
			a.impulse(impulse,fa,dt)
			b.impulse(-impulse,fb,dt)
			closing_speed = maxf(0.,-speed.dot(n))
			location = hit.location
			distance_from_guard = fa*a.cfg.blade_length
			normal_force = magnitude/dt
			sliding = tangent.length()
		var correction := n*hit.depth/inv
		a.project_contact(correction,fa)
		b.project_contact(-correction,fb)
	return normal_force>0 or guard_hit

func inverse_mass(w: Weapon,f: float) -> float:
	return 0.5+pow(w.grip+w.cfg.blade_length*f,2)/w.beam.inertia+pow(w.shape_at(f),2)/w.beam.mass
