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
var fleche := false # Launch edge. A held key cannot restart a halted attack.
var fleche_held := false
var duck := false
var lean := 0.0

func copy():
	var out = get_script().new()
	out.tick = tick
	out.initiated = initiated
	out.aim = aim
	out.hand = hand
	out.wrist = wrist
	out.roll = roll
	out.extension = extension
	out.speed = speed
	out.move = move
	out.step_press = step_press
	out.explosive = explosive
	out.bounce = bounce
	out.bounce_press = bounce_press
	out.length = length
	out.lunge = lunge
	out.depth = depth
	out.fleche = fleche
	out.fleche_held = fleche_held
	out.duck = duck
	out.lean = lean
	return out

func consume_edges() -> void:
	initiated = false
	lunge = false
	fleche = false
	step_press = 0
	bounce_press = false

func merge_edges(last) -> void:
	initiated = initiated or last.initiated
	lunge = lunge or last.lunge
	fleche = fleche or last.fleche
	bounce_press = bounce_press or last.bounce_press
	if not step_press: step_press = last.step_press

func state() -> Dictionary:
	var result := {}
	for property in get_property_list():
		if property.usage & PROPERTY_USAGE_SCRIPT_VARIABLE:
			result[property.name] = get(property.name)
	return result
