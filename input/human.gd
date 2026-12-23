extends RefCounted
const Command = preload("res://controllers/command.gd")
const AIM_MIN := Vector2(-1.4,-.4)
const AIM_MAX := Vector2(1.4,2.4)
const HAND_RANGE := .32
const RAPID_RATE := 4.1 # fraction of arm travel per second
const WHEEL_RATE := 1.28
const SWEEP_GAIN := 2.0
const DEFAULT_LINK_HAND := true
const DEFAULT_SWEEP_SPEED := 1.5 # m/s of hand travel in linked mode
const MIN_SWEEP_SPEED := .75
const MAX_SWEEP_SPEED := 1.75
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
var point_aim := c.aim
var sweep_speed := DEFAULT_SWEEP_SPEED:
	set(value):
		sweep_speed = clampf(value,MIN_SWEEP_SPEED,MAX_SWEEP_SPEED)
var sweep_target := Vector2.ZERO
var sweep_delta := Vector2.ZERO
var link_hand := DEFAULT_LINK_HAND:
	set(enabled):
		if link_hand==enabled: return
		link_hand = enabled
		cancel_sweep()
		apply_hand(c.hand)
var pending_step := 0
var pending_bounce := false
var last_direction := 0

func begin_exchange() -> void:
	# Drop both held inputs and accumulated targets from the previous touch.
	c = Command.new()
	point_aim = c.aim
	clear_keys()
	rapid = false
	wheel = 0

func clear_keys() -> void:
	down.clear()
	cancel_sweep()
	pending_step = 0
	pending_bounce = false
	last_direction = 0

func cancel_sweep() -> void:
	sweep_target = c.hand
	sweep_delta = Vector2.ZERO

func center_hand() -> void:
	sweep_target = Vector2.ZERO
	sweep_delta = Vector2.ZERO
	if not link_hand: apply_hand(Vector2.ZERO)

func apply_hand(position: Vector2) -> void:
	c.hand = position
	# A sweep includes a wrist turn. Keep its aim contribution separate so
	# centering also removes it, even if the sweep reached the aim limit.
	var sweep := SWEEP_GAIN*c.hand if link_hand else Vector2.ZERO
	c.aim = (point_aim+sweep).clamp(AIM_MIN,AIM_MAX)

func sample_sweep() -> void:
	# Sum mouse reports per physics tick. A reversal should take effect
	# immediately, without first traversing the unused part of a fast drag.
	if sweep_delta!=Vector2.ZERO:
		var remaining := sweep_target-c.hand
		if remaining.x*sweep_delta.x<0: sweep_target.x = c.hand.x
		if remaining.y*sweep_delta.y<0: sweep_target.y = c.hand.y
		sweep_target = (sweep_target+sweep_delta).limit_length(HAND_RANGE)
		sweep_delta = Vector2.ZERO
	if c.hand!=sweep_target:
		# Move both references together so the wrist does not receive the
		# entire turn before the hand can move. This also bounds recentering.
		apply_hand(c.hand.move_toward(sweep_target,sweep_speed/Engine.physics_ticks_per_second))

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
			if link_hand: sweep_delta += delta
			else: apply_hand((c.hand+delta).limit_length(HAND_RANGE))
		elif down.has("wrist"):
			c.wrist = (c.wrist+delta).limit_length(0.55)
		else:
			# Plain mouse input always moves the point immediately, including
			# when a linked sweep has already reached the edge of the range.
			c.aim = (c.aim+delta).clamp(AIM_MIN,AIM_MAX)
			point_aim = (c.aim-SWEEP_GAIN*c.hand).clamp(AIM_MIN,AIM_MAX) if link_hand else c.aim
		return ""
	var k := code(e)
	if not k or e.is_echo(): return ""
	var action = keys.find_key(wheel_code(k,reverse_wheel))
	if action == null: return ""
	if not e.is_pressed():
		if action=="hand" and auto_center: center_hand()
		down.erase(action)
		return ""
	if down.has(action) and k>0: return ""
	down[action] = true
	if action in ["forward","back","left","right","fleche","lunge","extend","bounce","duck","lean","away","more","less","retract"]: c.initiated = true
	match action:
		"center_hand": center_hand()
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
	if link_hand: sample_sweep()
	var push := axis("extend","retract")
	if push: c.extension = 1.0 if push>0 else 0.0
	elif rapid: c.extension = current
	rapid = push != 0
	c.extension = clampf(c.extension+wheel,0,1)
	c.speed = RAPID_RATE if rapid else WHEEL_RATE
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
