extends RefCounted
const Command = preload("res://controllers/command.gd")
var c := Command.new()
var keys := {"forward":KEY_W,"back":KEY_S,"left":KEY_A,"right":KEY_D,"lunge":KEY_F,"fleche":KEY_G,"quick":KEY_CTRL,"bounce":KEY_SPACE,"short":KEY_X,"duck":KEY_C,"lean":KEY_R,"away":KEY_V,"hand":KEY_SHIFT,"center_hand":-MOUSE_BUTTON_MIDDLE,"wrist":KEY_ALT,"pronate":KEY_Q,"supinate":KEY_E,"extend":-1,"retract":-2,"more":-MOUSE_BUTTON_WHEEL_UP,"less":-MOUSE_BUTTON_WHEEL_DOWN,"reset":KEY_T,"diagnostics":KEY_TAB,"skip":KEY_ENTER,"look":KEY_Z}
var down := {}
var sensitivity := 1.0
var stride := 0.36
var depth := 0.74
var wheel := 0.0
var reverse_wheel := OS.get_name()=="macOS"
var rapid := false
var auto_center := false
var pending_step := 0
var pending_bounce := false
var last_direction := 0

func begin_exchange() -> void:
	# Drop both held inputs and accumulated targets from the previous touch.
	c = Command.new()
	clear_keys()
	rapid = false
	wheel = 0

func clear_keys() -> void:
	down.clear()
	pending_step = 0
	pending_bounce = false
	last_direction = 0

static func code(e: InputEvent) -> int:
	if e is InputEventKey: return e.keycode
	if e is InputEventMouseButton: return -e.button_index
	return 0

# The mapping is its own inverse for event handling, labels and rebinding.
static func wheel_code(k: int,reverse: bool) -> int:
	if reverse:
		if k==-MOUSE_BUTTON_WHEEL_UP: return -MOUSE_BUTTON_WHEEL_DOWN
		if k==-MOUSE_BUTTON_WHEEL_DOWN: return -MOUSE_BUTTON_WHEEL_UP
	return k

func event(e: InputEvent) -> String:
	if e is InputEventMouseMotion:
		var delta: Vector2 = e.screen_relative*Vector2(1,-1)*sensitivity*0.0014
		if down.has("hand"):
			c.hand = (c.hand+delta).limit_length(0.32)
		elif down.has("wrist"):
			c.wrist = (c.wrist+delta).limit_length(0.55)
		else:
			c.aim = (c.aim+delta).clamp(Vector2(-1.4,-0.4),Vector2(1.4,2.4))
		return ""
	var k := code(e)
	if not k or e.is_echo(): return ""
	var action = keys.find_key(wheel_code(k,reverse_wheel))
	if action == null: return ""
	if not e.is_pressed():
		if action=="hand" and auto_center: c.hand = Vector2.ZERO
		down.erase(action)
		return ""
	if down.has(action) and k>0: return ""
	down[action] = true
	if action in ["forward","back","left","right","fleche","lunge","extend","bounce","duck","lean","away","more","less","retract"]: c.initiated = true
	match action:
		"center_hand": c.hand = Vector2.ZERO
		"forward","back":
			pending_step = 1 if action=="forward" else -1
			last_direction = pending_step
		"bounce": pending_bounce = true
		"lunge": c.lunge = true
		"fleche": c.fleche = true
		"more": wheel += 0.085
		"less": wheel -= 0.085
	return action

func axis(a: String,b: String) -> float:
	return float(down.has(a))-float(down.has(b))

func sample(tick: int, current: float) -> Command:
	c.tick = tick
	var push := axis("extend","retract")
	if push: c.extension = 1.0 if push>0 else 0.0
	elif rapid: c.extension = current
	rapid = push != 0
	c.extension = clampf(c.extension+wheel,0,1)
	c.speed = 3.7 if rapid else 1.15
	wheel = 0
	c.roll = clampf(c.roll+axis("supinate","pronate")*0.018,-1.5,1.5)
	c.step_press = pending_step
	pending_step = 0
	var advance := axis("forward","back")
	# Overlapping keys use the latest press. Also keep taps entirely between ticks.
	if down.has("forward") and down.has("back"): advance = last_direction
	if c.step_press: advance = c.step_press
	c.move = Vector2(axis("right","left"),advance).limit_length()
	c.explosive = down.has("quick")
	c.length = stride*(0.5 if down.has("short") else 1.0)
	c.depth = 1.03 if c.explosive else depth
	c.bounce_press = pending_bounce
	c.bounce = pending_bounce or down.has("bounce")
	pending_bounce = false
	c.duck = down.has("duck")
	c.lean = axis("lean","away")
	return c
