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
	test.call(taps(test,KEY_W,-1)<=65,"default advance plants within 0.27 s")
	for k in [KEY_W,KEY_S]:
		for tick in [18,44,61]:
			check_step(test,k,tick)
		check_bounce(test,k)
	check_rhythm(test)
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

func tap(h: Human,k: Key) -> void:
	h.event(key(k))
	h.event(key(k,false))

func check_step(test: Callable,k: Key,at: int) -> void:
	var h := Human.new()
	var body := Body.new()
	var start := body.center
	var direction := body.forward if k==KEY_W else -body.forward
	var first_reverse := -1
	var peak := 0.
	var planted := true
	tap(h,k)
	for i in 150:
		if i==at: tap(h,KEY_S if k==KEY_W else KEY_W)
		var before_front := body.front
		var before_rear := body.rear
		body.step(h.sample(i,body.w.extension),1./240)
		peak = maxf(peak,(body.center-start).dot(direction))
		if first_reverse<0 and body.velocity.dot(direction)<-.01: first_reverse = i
		# One foot supports the reversal, including a change of support.
		planted = planted and minf(body.front.y,body.rear.y)<.00001
		planted = planted and maxf(before_front.distance_to(body.front),before_rear.distance_to(body.rear))<.025
	test.call(first_reverse>=at and first_reverse-at<12,"check brakes and reverses within 50 ms")
	test.call(planted and body.center.distance_to(start)<.001 and body.phase=="ready","reversal returns to a stable guard")
	if at==18: test.call(peak<.17,"early check shortens the step before the first plant")

func check_bounce(test: Callable,k: Key) -> void:
	var h := Human.new()
	var body := Body.new()
	var start := body.center
	var direction := body.forward if k==KEY_W else -body.forward
	var heights := 0.
	var plants := []
	var distances := []
	h.event(key(KEY_SPACE))
	tap(h,k)
	for i in 120:
		if i==16: tap(h,KEY_S if k==KEY_W else KEY_W)
		if i==55: h.event(key(KEY_SPACE,false))
		body.step(h.sample(i,body.w.extension),1./240)
		heights = maxf(heights,body.lift)
		if body.footfall:
			plants.append(i+1)
			distances.append((body.center-start).dot(direction))
	test.call(plants.size()==2 and plants[1]<=96 and heights>.015 and heights<.032,"two low bounds in 0.4 s")
	test.call(distances.size()==2 and absf(distances[0]-.18)<.001 and absf(distances[1])<.001,
			"tap during flight changes the next push-off only")
	tap(h,KEY_SPACE)
	tap(h,k)
	for i in 52:
		if i==18: tap(h,KEY_F)
		body.step(h.sample(i,body.w.extension),1./240)
		h.c.lunge = false
		if i==20: test.call(body.phase=="hop" and body.lift>.015,"sub-tick Space tap launches one bounce")
	test.call(body.phase=="lunge" and body.rear.y<.001,"attack on landing in either direction")

func check_rhythm(test: Callable) -> void:
	var h := Human.new()
	var body := Body.new()
	h.event(key(KEY_W))
	var slowest := INF
	for i in 85:
		body.step(h.sample(i,body.w.extension),1./240)
		if i>=52 and i<77: slowest = minf(slowest,body.velocity.dot(body.forward))
	test.call(slowest>.65,"held advances carry pace across the plant")
	h.event(key(KEY_S))
	test.call(h.sample(85,0.).move.y<0,"opposite key wins while both are down")
	h.begin_exchange()
	body = Body.new()
	var start := body.center
	h.event(key(KEY_SPACE))
	for i in 57:
		if i==2: tap(h,KEY_W)
		if i==14: h.event(key(KEY_SPACE,false))
		body.step(h.sample(i,body.w.extension),1./240)
	test.call(body.phase=="ready" and absf((body.center-start).dot(body.forward)-.18)<.001,
			"direction during loading catches the current takeoff")
	tap(h,KEY_SPACE)
	h.clear_keys()
	var c := h.sample(58,0.)
	test.call(not c.bounce and not c.bounce_press,"pause cancels an unsampled bounce")
