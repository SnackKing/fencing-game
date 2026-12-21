extends RefCounted
var center := Vector3(0,1.24,-1.56)
var hits := 0
var ready := true
func step(w, dt: float) -> bool:
	var p: Vector3 = w.tip()-center
	var inside := Vector2(p.x,p.y).length() <= 0.175
	var stamp: float = w.button.sample(-p.z if inside else -1.0,-w.free_tangent.z,false,dt)
	if inside and w.button.force > 0:
		w.impulse(Vector3.BACK*w.button.force*dt,1.0,dt)
	if p.z > 0.08: ready = true
	if stamp >= 0 and ready:
		hits += 1
		ready = false
		return true
	return false
