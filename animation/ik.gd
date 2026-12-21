extends RefCounted
static func hinge(root: Vector3,end: Vector3,pole: Vector3,a: float,b: float) -> Vector3:
	var direction := (end-root).normalized()
	var d := clampf(root.distance_to(end),absf(a-b)+0.001,a+b-0.001)
	var x := (a*a-b*b+d*d)/(2*d)
	return root+direction*x+pole.slide(direction).normalized()*sqrt(maxf(0,a*a-x*x))
