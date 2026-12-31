extends RefCounted
const Command = preload("res://controllers/command.gd")
const AIM_MIN := Vector2(-1.4,-.4)
const AIM_MAX := Vector2(1.4,2.4)
const HAND_RANGE := .32
const RAPID_RATE := 4.1 # fraction of arm travel per second
const WHEEL_RATE := 1.28
const EXTENSION_STEP := .085
const SHIFT_HOLD_TIME := .060 # s before a stationary press becomes a held extension
const DRAG_THRESHOLD := 3.0 # pixels of travel distinguish a drag from click jitter
const SWEEP_GAIN := 2.0
const DEFAULT_LINK_HAND := true
const DEFAULT_SWEEP_SENSITIVITY := 1.5
const MIN_SWEEP_SENSITIVITY := .3
const MAX_SWEEP_SENSITIVITY := 2.5
const DEFAULT_SWEEP_SPEED := 1.5 # m/s of hand travel in linked mode
const MIN_SWEEP_SPEED := .75
const MAX_SWEEP_SPEED := 1.75
var c := Command.new()
var keys := {"forward":KEY_W,"back":KEY_S,"left":KEY_A,"right":KEY_D,"lunge":KEY_F,"fleche":KEY_G,"quick":KEY_CTRL,"bounce":KEY_SPACE,"short":KEY_X,"duck":KEY_C,"lean":KEY_R,"away":KEY_V,"hand":KEY_SHIFT,"center_hand":-MOUSE_BUTTON_MIDDLE,"wrist":KEY_ALT,"pronate":KEY_Q,"supinate":KEY_E,"extend":-1,"retract":-2,"more":-MOUSE_BUTTON_WHEEL_UP,"less":-MOUSE_BUTTON_WHEEL_DOWN,"reset":KEY_T,"switch_hand":KEY_H,"diagnostics":KEY_TAB,"skip":KEY_ENTER,"look":KEY_Z}
var down := {}
# Once movement chooses a drag it stays one until that button is released.
var drag_buttons: Array[String] = []
var extend_wait := 0.
var click_motion := Vector2.ZERO
var shift_minimum := 0.
var sensitivity := 1.0
var sweep_sensitivity := DEFAULT_SWEEP_SENSITIVITY:
	set(value):
		sweep_sensitivity = clampf(value,MIN_SWEEP_SENSITIVITY,MAX_SWEEP_SENSITIVITY)
var stride := 0.36
var depth := 0.74
var wheel := 0.0
var reverse_wheel := OS.get_name()=="macOS"
var rapid := false
var auto_center := false
var auto_roll := true:
	set(enabled):
		if auto_roll!=enabled: manual_roll = false
		auto_roll = enabled
var weapon_hand := 1.
var manual_roll := false
var lesson_roll := 0.
var point_aim := c.aim
var sweep_speed := DEFAULT_SWEEP_SPEED:
	set(value):
		sweep_speed = clampf(value,MIN_SWEEP_SPEED,MAX_SWEEP_SPEED)
var sweep_target := Vector2.ZERO
var sweep_delta := Vector2.ZERO
var centering := false
var link_hand := DEFAULT_LINK_HAND:
	set(enabled):
		if link_hand==enabled: return
		link_hand = enabled
		cancel_sweep()
var pending_step := 0
var pending_bounce := false
var last_direction := 0

func begin_exchange() -> void:
	# Drop both held inputs and accumulated targets from the previous touch.
	c = Command.new()
	manual_roll = false
	point_aim = c.aim
	clear_keys()
	rapid = false
	wheel = 0

func clear_keys() -> void:
	down.clear()
	c.fleche = false
	c.fleche_held = false
	drag_buttons.clear()
	extend_wait = 0.
	click_motion = Vector2.ZERO
	shift_minimum = 0.
	cancel_sweep()
	pending_step = 0
	pending_bounce = false
	last_direction = 0

func cancel_sweep() -> void:
	sweep_target = c.hand
	sweep_delta = Vector2.ZERO
	centering = false

func center_hand() -> void:
	manual_roll = false
	sweep_target = Vector2.ZERO
	sweep_delta = Vector2.ZERO
	centering = c.aim != point_aim
	if not centering: c.hand = Vector2.ZERO

# Allow the hand to rise across the mask without increasing the lateral
# sweep or downward travel. The arm still stops at anatomical reach.
static func hand_limit(offset: Vector2) -> Vector2:
	var lift := Vector2(0,clampf(offset.y,0.,.20))
	return lift+(offset-lift).limit_length(HAND_RANGE)

func sample_sweep() -> void:
	var step := sweep_speed/Engine.physics_ticks_per_second
	if centering:
		c.hand = c.hand.move_toward(Vector2.ZERO,step)
		c.aim = c.aim.move_toward(point_aim,SWEEP_GAIN*step)
		centering = c.hand!=Vector2.ZERO or c.aim!=point_aim
		return
	# Sum mouse reports per physics tick. A reversal should take effect
	# immediately, without first traversing the unused part of a fast drag.
	if sweep_delta!=Vector2.ZERO:
		var remaining := sweep_target-c.hand
		if remaining.x*sweep_delta.x<0: sweep_target.x = c.hand.x
		if remaining.y*sweep_delta.y<0: sweep_target.y = c.hand.y
		sweep_target = hand_limit(sweep_target+sweep_delta)
		sweep_delta = Vector2.ZERO
	if c.hand!=sweep_target:
		# Only travel during a linked sweep turns the point. A preceding
		# hand-only offset must never be added when the player switches.
		var next := c.hand.move_toward(sweep_target,step)
		c.aim = (c.aim+SWEEP_GAIN*(next-c.hand)).clamp(AIM_MIN,AIM_MAX)
		c.hand = next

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
		var movement: Vector2 = e.screen_relative
		if extend_wait>0.:
			click_motion += movement
			if click_motion.length()<DRAG_THRESHOLD: return ""
			movement = click_motion
			extend_wait = 0.
		var travel := movement*Vector2(1,-1)*0.0014
		var delta := travel*sensitivity
		if down.has("hand"):
			var linked := link_hand if drag_buttons.is_empty() else drag_buttons[-1]=="extend"
			if linked:
				if centering: cancel_sweep()
				sweep_delta += travel*sweep_sensitivity
			else:
				c.hand = hand_limit(c.hand+delta)
				cancel_sweep()
		elif down.has("wrist"):
			c.wrist = (c.wrist+delta).limit_length(0.55)
		else:
			# Plain mouse input always moves the point immediately, including
			# when a linked sweep has already reached the edge of the range.
			var aim := (c.aim+delta).clamp(AIM_MIN,AIM_MAX)
			point_aim = (point_aim+(aim-c.aim)).clamp(AIM_MIN,AIM_MAX)
			c.aim = aim
		return ""
	var k := code(e)
	if not k or e.is_echo(): return ""
	var action = keys.find_key(wheel_code(k,reverse_wheel))
	if action == null: return ""
	if not e.is_pressed():
		if extend_wait>0. and action in ["hand","extend"]:
			# A quick click can fall entirely between two physics samples.
			# Releasing the modifier first cancels an undecided press.
			if action=="extend":
				wheel += EXTENSION_STEP
				c.initiated = true
			extend_wait = 0.
		if action=="hand" and auto_center: center_hand()
		down.erase(action)
		drag_buttons.erase(action)
		return ""
	if action in drag_buttons or (down.has(action) and k>0): return ""
	if down.has("hand") and action in ["extend","retract"]:
		extend_wait = SHIFT_HOLD_TIME if action=="extend" and drag_buttons.is_empty() else 0.
		click_motion = Vector2.ZERO
		drag_buttons.append(action)
		if action=="retract": cancel_sweep()
		return ""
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
		"more": wheel += EXTENSION_STEP
		"less": wheel -= EXTENSION_STEP
	return action

func axis(a: String,b: String) -> float:
	return float(down.has(a))-float(down.has(b))

func sample_roll() -> void:
	var turn := axis("supinate","pronate")
	if turn:
		manual_roll = true
		c.roll = clampf(c.roll+turn*.018,-1.5,1.5)
	elif auto_roll and not manual_roll:
		# Only the player's own hand and point are available here. A low
		# point across a raised hand rolls over, an open guard turns up.
		var across := (.18+c.hand.x*weapon_hand-c.aim.x*weapon_hand)
		var low := smoothstep(.04,.35,1.20+c.hand.y-c.aim.y)
		var closed := low*smoothstep(.05,.30,across+c.hand.y)*smoothstep(.04,.20,c.hand.length())
		var amount := smoothstep(.035,.19,absf(c.hand.x))
		var target := lerpf(.48*amount,-1.28,closed)
		if lesson_roll!=0.: target = lesson_roll
		c.roll = move_toward(c.roll,target,4.32/Engine.physics_ticks_per_second)

func sample(tick: int, current: float) -> Command:
	c.tick = tick
	if extend_wait>0.:
		extend_wait = maxf(0.,extend_wait-1./Engine.physics_ticks_per_second)
		if extend_wait==0.:
			down.extend = true
			# A click just past the hold threshold should still advance
			# at least one tap while the physical arm is accelerating.
			shift_minimum = minf(1.,current+EXTENSION_STEP)
			c.initiated = true
	sample_sweep()
	var push := axis("extend","retract")
	if push: c.extension = 1.0 if push>0 else 0.0
	elif rapid: c.extension = maxf(current,shift_minimum)
	if push<=0.: shift_minimum = 0.
	rapid = push != 0
	c.extension = clampf(c.extension+wheel,0,1)
	c.speed = RAPID_RATE if rapid else WHEEL_RATE
	wheel = 0
	sample_roll()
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
	c.fleche_held = down.has("fleche")
	c.duck = down.has("duck")
	c.lean = axis("lean","away")
	return c
