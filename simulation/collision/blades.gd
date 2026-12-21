extends RefCounted
## Swept span pairs. Distance can close no faster than the sum of
## the greatest endpoint speeds, even as the closest features change.
const Weapon = preload("res://simulation/weapons/epee.gd")
var sliding := 0.0
var normal_force := 0.0
var location := Vector3.ZERO
var guard_hit := false

func bounds(w: Weapon) -> Array[AABB]:
	var boxes: Array[AABB] = []
	for i in range(0,w.beam.n,4):
		var box := AABB(w.old[i],Vector3.ZERO)
		for k in range(i,mini(i+4,w.beam.n)+1):
			box = box.expand(w.old[k]).expand(w.points[k])
		boxes.append(box.grow(0.007))
	return boxes

func sweep(a: Vector3,b: Vector3,c: Vector3,d: Vector3,da: Vector3,db: Vector3,dc: Vector3,dd: Vector3,r: float) -> Array:
	var bound := maxf(da.length(),db.length())+maxf(dc.length(),dd.length())
	var t := 0.0
	for iteration in 24:
		var x := a+da*t
		var y := b+db*t
		var z := c+dc*t
		var h := d+dd*t
		var pair := Geometry3D.get_closest_points_between_segments(x,y,z,h)
		var delta := pair[0]-pair[1]
		var gap := delta.length()-r
		if gap<0.00002:
			var u := clampf((pair[0]-x).dot(y-x)/maxf(1e-10,x.distance_squared_to(y)),0,1)
			var v := clampf((pair[1]-z).dot(h-z)/maxf(1e-10,z.distance_squared_to(h)),0,1)
			var rel := da.lerp(db,u)-dc.lerp(dd,v)
			return [t,delta.normalized() if delta.length()>0.00001 else -rel.normalized(),u,v,rel,gap,pair[0]]
		if gap>bound*(1-t): break
		t += gap/maxf(1e-9,bound)
	return []

func solve(a: Weapon,b: Weapon,dt: float) -> bool:
	normal_force = 0
	sliding = 0
	guard_hit = false
	if a.guard.distance_squared_to(b.guard)>3.7: return false
	var boxes := bounds(a)
	var other := bounds(b)
	var best := []
	var fa := 0.0
	var fb := 0.0
	for p in boxes.size():
		for q in other.size():
			if not boxes[p].intersects(other[q]): continue
			for i in range(p*4,mini(p*4+4,a.beam.n)):
				for j in range(q*4,mini(q*4+4,b.beam.n)):
					var r := 0.012-0.0035*(float(i)/a.beam.n+float(j)/b.beam.n)
					var hit := sweep(a.old[i],a.old[i+1],b.old[j],b.old[j+1],a.points[i]-a.old[i],a.points[i+1]-a.old[i+1],b.points[j]-b.old[j],b.points[j+1]-b.old[j+1],r)
					if hit and (not best or hit[0]<best[0] or (hit[0]==best[0] and hit[5]<best[5])):
						best = hit
						fa = (i+hit[2])/a.beam.n
						fb = (j+hit[3])/b.beam.n
	for w in [a,b]:
		var opponent := b if w==a else a
		var center := opponent.guard-opponent.axis*0.032
		for i in w.beam.n:
			var pos := Geometry3D.get_closest_point_to_segment(center,w.points[i],w.points[i+1])
			if pos.distance_squared_to(center)>0.0045: continue
			guard_hit = true
			var j := (pos-center).normalized()*minf(0.18,(0.068-pos.distance_to(center))*8)
			w.impulse(j,float(i+1)/w.beam.n,dt)
			opponent.impulse(-j,0,dt)
			break
	if not best: return guard_hit
	var n: Vector3 = best[1]
	var speed: Vector3 = best[4]/dt
	var tangent := speed.slide(n)
	var inv := inverse_mass(a,fa)+inverse_mass(b,fb)
	var magnitude := clampf((-1.15*speed.dot(n)-0.4*best[5]/dt)/inv,0,0.45)
	var j := n*magnitude-tangent.normalized()*minf(magnitude*a.cfg.friction,tangent.length()/inv)
	a.impulse(j,fa,dt)
	b.impulse(-j,fb,dt)
	# Project closing motion back to the incident side of the contact.
	var correction := maxf(0,-best[5]-(1.0-best[0])*best[4].dot(n))/inv
	project(a,fa,n*correction)
	project(b,fb,-n*correction)
	location = best[6]
	normal_force = magnitude/dt
	sliding = tangent.length()
	return true

func inverse_mass(w: Weapon,f: float) -> float:
	return 0.5+pow(w.grip+0.9*f,2)/w.beam.inertia+pow(w.beam.shape[roundi(f*w.beam.n)],2)/w.beam.mass

func project(w: Weapon,f: float,j: Vector3) -> void:
	var v := j*inverse_mass(w,f)
	var transverse := Vector2(v.dot(w.right),v.dot(w.up))
	var amount := minf(1,2*f)
	w.beam.bend += transverse*amount
	w.recoil += v*(1-amount)
	for i in w.beam.n+1:
		w.points[i] += v*minf(1,float(i)/maxf(1,w.beam.n*f))
