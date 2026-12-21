extends RefCounted
var value := 0.0
func step(dt: float,effort: float) -> void:
	value = clampf(value+dt*(effort*0.022-0.009),0,1)
