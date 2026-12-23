extends RefCounted
## One body-relative control sample. Actions are edges, directions are held.
const GUARD_AIM := Vector2(0,1.65)
const GUARD_EXTENSION := 0.40
var tick := 0
var initiated := false
var aim := GUARD_AIM
var hand := Vector2.ZERO
var wrist := Vector2.ZERO
var roll := 0.0
var extension := GUARD_EXTENSION
var speed := 2.8
var move := Vector2.ZERO
var step_press := 0 # Signed leading edge, independent of a sustained direction.
var explosive := false
var bounce := false
var bounce_press := false
var length := 0.36
var lunge := false
var depth := 0.75
var fleche := false
var duck := false
var lean := 0.0

func state() -> Dictionary:
	var result := {}
	for property in get_property_list():
		if property.usage & PROPERTY_USAGE_SCRIPT_VARIABLE:
			result[property.name] = get(property.name)
	return result
