extends RefCounted
const Athlete = preload("res://simulation/biomechanics/athlete.gd")
## Surface penetration resolved against a compliant target. A guard screens
## the glove. Axial loading is required even when the tip overlaps a limb.
func sample(a: Athlete,b: Athlete,dt: float) -> float:
	var w := a.w
	var tip := w.tip()
	var guard := b.w.guard-b.w.axis*0.032
	var earth := tip.y<0.004 or tip.distance_to(guard)<0.069 or tip.distance_to(b.w.tip())<0.008
	var depth := -1.0
	var normal := Vector3.UP
	if not earth:
		for part in b.targets:
			var nearest: Vector3 = part[0] if part[0]==part[1] else Geometry3D.get_closest_point_to_segment(tip,part[0],part[1])
			var delta := tip-nearest
			var penetration: float = part[2]+0.004-delta.length()
			if penetration>depth:
				depth = penetration
				normal = delta.normalized()
	var stamp := w.button.sample(depth,-w.axis.dot(normal),earth,dt)
	if depth>0:
		var reaction := normal*maxf(w.button.force,minf(18,depth*500))*dt
		w.impulse(reaction,1,dt)
	return stamp
