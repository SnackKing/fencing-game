extends RefCounted
const Human = preload("res://input/human.gd")
const Body = preload("res://simulation/biomechanics/athlete.gd")
const Prefs = preload("res://core/preferences.gd")

static func key(code: Key,pressed := true) -> InputEventKey:
	var e := InputEventKey.new()
	e.keycode = code
	e.pressed = pressed
	return e

func run(test: Callable) -> void:
	var h := Human.new()
	var motion := InputEventMouseMotion.new()
	motion.screen_relative = Vector2(36,18)
	var aim := h.c.aim
	h.event(key(KEY_SHIFT))
	h.event(motion)
	var c := h.sample(1,0.25)
	test.call(c.aim==aim and c.hand.x>0 and c.hand.y<0 and not c.explosive,"Shift moves hand")
	h.event(key(KEY_SHIFT,false))
	test.call(c.hand!=Vector2.ZERO,"default holds hand when Shift released")
	var middle := InputEventMouseButton.new()
	middle.button_index = MOUSE_BUTTON_MIDDLE
	middle.pressed = true
	h.event(middle)
	test.call(c.hand==Vector2.ZERO and c.aim==aim and c.extension==0.25,"middle click only centers hand")
	h.auto_center = true
	h.event(key(KEY_SHIFT))
	h.event(motion)
	h.event(key(KEY_SHIFT,false))
	test.call(c.hand==Vector2.ZERO,"optional Shift release centers hand")
	h.event(key(KEY_CTRL))
	test.call(h.sample(2,0.25).explosive,"Ctrl accelerates")
	for reverse in [true,false]:
		h.reverse_wheel = reverse
		var scroll := InputEventMouseButton.new()
		scroll.pressed = true
		scroll.button_index = MOUSE_BUTTON_WHEEL_DOWN if reverse else MOUSE_BUTTON_WHEEL_UP
		h.event(scroll)
		test.call(h.sample(3,0.25).extension>0.25,"forward wheel extends")
		scroll.button_index = MOUSE_BUTTON_WHEEL_UP if reverse else MOUSE_BUTTON_WHEEL_DOWN
		h.event(scroll)
		test.call(is_equal_approx(h.sample(4,0.25).extension,0.25),"backward wheel retracts")
	for bounce in [false,true]:
		h = Human.new()
		var body := Body.new()
		h.event(key(KEY_W))
		if bounce: h.event(key(KEY_SPACE))
		var starts := 0
		for i in 380:
			if i==20: h.event(key(KEY_G))
			if i==240:
				h.event(key(KEY_W,false))
				h.event(key(KEY_SPACE,false))
			var phase := body.phase
			var sample := h.sample(i,body.w.extension)
			body.step(sample,1.0/240)
			sample.fleche = false
			if phase!="cross" and body.phase=="cross": starts += 1
		test.call(starts==1 and body.center.z<0.4,"one G press through "+("hop" if bounce else "step"))
	for k in [KEY_W,KEY_S]:
		var fast := taps(test,k,23)
		var measured := taps(test,k,56)
		test.call(fast<measured and measured<172,"earlier second tap gives faster footwork")
	taps(test,KEY_W,-1)
	var p := Prefs.new()
	p.file = "user://test-legacy-controls.cfg"
	var cfg := ConfigFile.new()
	cfg.set_value("bindings","hand",KEY_CTRL)
	cfg.set_value("bindings","quick",KEY_SHIFT)
	cfg.set_value("bindings","wrist",KEY_K)
	cfg.set_value("bindings","look",-MOUSE_BUTTON_MIDDLE)
	cfg.save(p.file)
	p.read()
	test.call(p.keys.center_hand==KEY_B and p.keys.look==-MOUSE_BUTTON_MIDDLE,"preserve old middle click binding")
	test.call(p.keys.hand==KEY_SHIFT and p.keys.quick==KEY_CTRL and p.keys.wrist==KEY_K,
			"move only old default modifiers")
	cfg.set_value("bindings","hand",KEY_J)
	cfg.set_value("bindings","more",-MOUSE_BUTTON_WHEEL_DOWN)
	cfg.set_value("bindings","less",-MOUSE_BUTTON_WHEEL_UP)
	cfg.save(p.file)
	p.read()
	test.call(p.keys.hand==KEY_J and p.keys.quick==KEY_SHIFT and not p.data.reverse_wheel,
			"respect custom bindings and wheel direction")
	p.keys.hand = KEY_CTRL
	p.data.reverse_wheel = 1
	p.save()
	p.read()
	test.call(p.keys.hand==KEY_CTRL and p.data.reverse_wheel,"saved options override migration")

func taps(test: Callable,k: Key,second: int) -> int:
	var h := Human.new()
	var body := Body.new()
	var start := body.center
	var plants := 0
	var finish := 0
	for i in 210:
		if i==0 or i==second:
			h.event(key(k))
			h.event(key(k,false))
		body.step(h.sample(i,body.w.extension),1.0/240)
		if body.footfall:
			plants += 1
			finish = i+1
	var count := 1 if second<0 else 2
	var displacement := (body.center-start).dot(body.forward)
	var expected := count*h.stride*(1 if k==KEY_W else -1)
	test.call(plants==count and absf(displacement-expected)<0.001,"one planted step per tap")
	if second>=0: print("Double step ",k," interval ",second," ticks, finished ",finish)
	return finish
