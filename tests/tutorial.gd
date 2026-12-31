extends RefCounted
## Exercise the graded courses through ordinary key, mouse and wheel events.
const Tutorial = preload("res://practice/tutorial.gd")
const Human = preload("res://input/human.gd")
const World = preload("res://simulation/world.gd")
const Controls = preload("res://tests/controls.gd")
const Lines = preload("res://tests/parry_lines.gd")
var h: Human
var t: Tutorial
var w: World

func begin(title: String,hand := 1.,french := false,speed := Human.DEFAULT_SWEEP_SPEED,coach := 0.) -> void:
	var hard := title in Tutorial.ADVANCED
	var list := Tutorial.ADVANCED if hard else Tutorial.BASIC
	t = Tutorial.new(hard,list.find(title),{})
	w = World.new(t.mode,hand,french,hand if coach==0. else coach)
	h = Human.new()
	h.sweep_speed = speed
	h.reverse_wheel = false
	t.setup(w,h)

func event(e: InputEvent) -> void:
	t.input(h.event(e))

func move(travel: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.screen_relative = travel*Vector2(1,-1)/.0014
	event(motion)

func tap(code: Key) -> void:
	event(Controls.key(code))
	event(Controls.key(code,false))

func drag(offset: Vector2,linked: bool) -> void:
	event(Controls.key(KEY_SHIFT))
	var button := MOUSE_BUTTON_LEFT if linked else MOUSE_BUTTON_RIGHT
	event(Controls.mouse(button))
	move(offset/(h.sweep_sensitivity if linked else h.sensitivity))
	event(Controls.mouse(button,false))
	event(Controls.key(KEY_SHIFT,false))

func run_frames(count: int) -> void:
	for i in count:
		if not t.takes_tick(h): continue
		var c := h.sample(w.tick,w.a.w.extension)
		w.step(c,t.partner(w))
		t.coach(w,h)
		c.initiated = false
		c.lunge = false
		c.fleche = false

func basic(title: String) -> void:
	match title:
		"Point control": move(Vector2(0,-.41))
		"Reach and recover":
			move(Vector2(0,-.41))
			run_frames(180)
			event(Controls.mouse(1))
			run_frames(160)
			event(Controls.mouse(1,false))
			event(Controls.mouse(2))
		"Fine extension":
			event(Controls.mouse(MOUSE_BUTTON_WHEEL_UP))
			run_frames(100)
			event(Controls.mouse(MOUSE_BUTTON_WHEEL_DOWN))
		"Move the guard": drag(Vector2(.20,0),false)
		"Sweep and center":
			drag(Vector2(-.25,0),true)
			run_frames(80)
			event(Controls.mouse(MOUSE_BUTTON_MIDDLE))
		"Forearm rotation":
			event(Controls.key(KEY_Q))
			run_frames(94)
			event(Controls.key(KEY_Q,false))
			event(Controls.key(KEY_E))
		"Wrist angle":
			event(Controls.key(KEY_ALT))
			move(Vector2(0,-.23))
		"Distance":
			tap(KEY_W)
			run_frames(100)
			tap(KEY_S)
		"Side steps":
			for key in [KEY_D,KEY_A]:
				event(Controls.key(key))
				run_frames(1)
				event(Controls.key(key,false))
				run_frames(90)
		"Short and quick steps":
			event(Controls.key(KEY_X))
			tap(KEY_W)
			run_frames(80)
			event(Controls.key(KEY_X,false))
			event(Controls.key(KEY_CTRL))
			tap(KEY_S)
		"Body movement":
			for key in [KEY_R,KEY_V,KEY_C]:
				event(Controls.key(key))
				run_frames(100)
				event(Controls.key(key,false))
		"Bounce": tap(KEY_SPACE)
		"Lunge and recover":
			tap(KEY_F)
			run_frames(100)
			event(Controls.key(KEY_S))
			run_frames(1)
			event(Controls.key(KEY_S,false))
		"Flèche":
			event(Controls.mouse(1))
			run_frames(95)
			event(Controls.key(KEY_G))
			run_frames(180)
			event(Controls.key(KEY_G,false))
			run_frames(35)
		"Running finish":
			event(Controls.key(KEY_D))
			event(Controls.key(KEY_G))
			run_frames(155)
			event(Controls.key(KEY_D,false))
			run_frames(260)
			event(Controls.key(KEY_G,false))
	run_frames(240)

func blade_lesson(title: String,slow := false) -> void:
	match title:
		"High feint":
			for i in 3: event(Controls.mouse(MOUSE_BUTTON_WHEEL_UP))
			run_frames(125)
			move(Vector2(0,-.47))
			run_frames(80)
			event(Controls.mouse(1))
		"Disengage":
			for target in [Vector2(0,1.),Vector2(-.42*w.a.hand,1.),Vector2(-.42*w.a.hand,1.38)]:
				move(target-h.c.aim)
				run_frames(130)
		"Beat","Forte pressure":
			move(Vector2(0,-.392))
			run_frames(200)
			var frames := 160 if title=="Forte pressure" else (412 if slow else 40)
			for i in frames:
				move(Vector2(-.252*w.a.hand/frames,0))
				run_frames(1)
		"Flick":
			move(Vector2((-.23 if w.a.hand==w.b.hand else -.085)*w.a.hand,.05))
			run_frames(110)
			drag(Vector2(0,.23),false)
			run_frames(120)
			event(Controls.key(KEY_X))
			tap(KEY_W)
			run_frames(70)
			event(Controls.key(KEY_X,false))
			event(Controls.mouse(1))
			run_frames(300)
			var frames := 630 if slow else 76
			for i in frames:
				move(Vector2(0,-(.35 if w.a.w.french else .34)/frames))
				run_frames(1)
	run_frames(680)

func defense(test: Callable,wrong := false,return_steps := 1) -> void:
	var fixture = Lines.new().lines[t.parry.number-1]
	var flip := Vector2(w.a.hand,1.)
	if not h.auto_roll: event(Controls.key(KEY_Q if fixture.roll_ticks<0 else KEY_E))
	move(fixture.aim*flip-h.c.aim)
	drag(fixture.start*flip,false)
	run_frames(580)
	var tick := w.tick
	run_frames(90)
	test.call(w.tick==tick and not t.failure and not t.done and t.parry.clock==t.parry.cue,
			t.title+" waits for the player at the catch")
	var travel: Vector2 = (fixture.finish-fixture.start)*flip
	if wrong: travel *= -.6
	drag(travel,true)
	run_frames(860)
	if t.title=="Parry and riposte":
		test.call(not t.done and not t.failure and t.parry.clock==405,"parry alone cannot pass riposte")
		var stroke := (Vector2(0,1.30)-h.c.aim)/return_steps
		event(Controls.mouse(1))
		for i in return_steps:
			move(stroke)
			run_frames(5)
		run_frames(810)

# The coach must actually hit the advertised line if the defender holds
# the preparation without making the catch. Use the same incoming command
# as the lesson, letting the exercise run through the pause for this trial.
func unopposed(test: Callable) -> void:
	var p := t.parry
	if not h.auto_roll: event(Controls.key(KEY_Q if p.pronate else KEY_E))
	move(p.aim-h.c.aim)
	drag(p.start,false)
	run_frames(580)
	for i in 260:
		w.step(h.sample(w.tick,w.a.w.extension),t.partner(w))
		t.coach(w,h)
		if w.hits[1]>=0: break
	var point := w.b.w.tip()
	var x := point.x*w.a.hand
	var part := w.b.w.load_contact.part
	var correct: bool = w.hits[1]>=0 and not t.done and not t.failure.is_empty()
	match p.number:
		1,4: correct = correct and x<-.02 and point.y>1.25 and part==6
		2,8: correct = correct and x>.04 and point.y<1.15 and part==6
		3,6: correct = correct and x>.10 and point.y>1.25 and part==7
		5,7: correct = correct and x<-.02 and point.y<1.15 and part==6
		9: correct = correct and point.y>1.50 and part==8
	test.call(correct,t.title+" unopposed touch on "+p.TARGETS[p.number-1])

func run(test: Callable) -> void:
	for title in Tutorial.BASIC:
		begin(title)
		run_frames(120)
		test.call(not t.done and not t.failure,title+" waits for user input")
		basic(title)
		test.call(t.done and t.passed.has(t.index),title+" complete")
	begin("Reach and recover",-1.,true)
	basic(t.title)
	test.call(t.done,"French grip reaches and rearms the target")
	begin("High feint")
	event(Controls.mouse(4))
	event(Controls.mouse(4))
	run_frames(135)
	test.call(t.stage==1 and not t.done and not w.drills.hits[0],"two wheel increments threaten the mask without scoring")
	move(Vector2(0,-.47))
	run_frames(80)
	test.call(t.stage==2 and not t.done,"changing line still requires a finish")
	event(Controls.mouse(1))
	run_frames(165)
	test.call(t.done and w.a.w.load_contact.part==6,"high feint ends in a real torso touch")
	begin("High feint")
	move(Vector2(0,-.47))
	event(Controls.mouse(1))
	run_frames(180)
	test.call(not t.done and not t.failure.is_empty(),"a straight low touch cannot pass the feint")
	begin("Forearm rotation",-1.)
	move(Vector2(0,-.65))
	drag(Vector2(0,.24),false)
	run_frames(135)
	test.call(t.stage==1 and w.a.w.roll>.85,"raised hand with a low point pronates a left-handed fencer")
	drag(Vector2(.24,-.24),false)
	move(Vector2(0,.65))
	run_frames(185)
	test.call(t.done and not h.manual_roll,"automatic rotation lesson needs no keyboard roll")
	begin("Prime",-1.,false,1.5,1.)
	move(Vector2(-.15,-1.))
	run_frames(90)
	test.call(t.point_set and not t.hand_set,"approximate point setup stays ready while placing the guard")
	drag(Vector2(-.02,.30),false)
	run_frames(450)
	test.call(t.parry.clock==t.parry.cue and t.hand_set,"approximate hand setup reaches the pause")
	drag(Vector2(.33,.014),true)
	run_frames(810)
	test.call(t.done,"an approximate starting pose still needs a real parry")
	for title in ["Double advance","Double retreat","Check step","Advance–lunge"]:
		begin(title)
		tap(KEY_S if title=="Double retreat" else KEY_W)
		run_frames(54)
		if title=="Advance–lunge": event(Controls.mouse(1))
		tap({"Double advance":KEY_W,"Double retreat":KEY_S,"Check step":KEY_S,"Advance–lunge":KEY_F}[title])
		run_frames(350)
		test.call(t.done,title+" in tempo")
	for hand in [1.,-1.]:
		for french in [false,true]:
			for title in Tutorial.ADVANCED.slice(Tutorial.ADVANCED.find("High feint")):
				begin(title,hand,french)
				if t.parry: defense(test)
				else: blade_lesson(title)
				test.call(t.done and not t.failure,"%s, hand %d, French %s. %s %s"%[title,hand,french,t.task,t.failure])
	for hand in [1.,-1.]:
		for coach in [hand,-hand]:
			for title in Tutorial.Parry.NAMES:
				begin(title,hand,false,1.5,coach)
				unopposed(test)
		for french in [false,true]:
			for title in Tutorial.ADVANCED.slice(4):
				begin(title,hand,french,1.5,-hand)
				if t.parry: defense(test)
				else: blade_lesson(title)
				test.call(t.done and not t.failure,"mixed hands %s, hand %d, French %s. %s %s"%[title,hand,french,t.task,t.failure])
	begin("Prime")
	h.auto_roll = false
	defense(test)
	test.call(t.done,"manual rotation remains available")
	for coach in [-1.,1.]:
		begin("Parry and riposte",1.,false,1.5,coach)
		defense(test,false,12)
		test.call(t.done,"smooth return in opposition against either coach hand")
	begin("Septime",1.,true,Human.MIN_SWEEP_SPEED)
	defense(test)
	test.call(t.done,"low inside defense with a French grip at minimum sweep speed")
	begin("Quarte")
	event(Controls.key(KEY_E))
	move(t.parry.aim-h.c.aim)
	run_frames(580)
	move(Vector2(.002,0))
	run_frames(8)
	test.call(t.parry.clock==t.parry.cue,"small mouse jitter leaves the catch paused")
	move(Vector2(-.025,0))
	run_frames(8)
	test.call(t.parry.clock>t.parry.cue,"independent point movement can restart the action")
	for title in ["Beat","Flick"]:
		begin(title)
		blade_lesson(title,true)
		test.call(not t.done and t.passed.is_empty(),"slow movement cannot pass "+title)
	begin("Quarte",-1.)
	defense(test,true)
	test.call(not t.done and not t.failure.is_empty(),"wrong sweep cannot pass quarte")
	begin("Fine extension")
	event(Controls.mouse(1))
	run_frames(100)
	event(Controls.mouse(1,false))
	run_frames(90)
	test.call(t.stage==0,"held extension cannot pass wheel exercise")
	begin("Double advance")
	event(Controls.key(KEY_W))
	run_frames(430)
	test.call(not t.done and not t.failure.is_empty(),"continuous advance is not a double tap")
