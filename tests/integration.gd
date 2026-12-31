extends SceneTree
const Controls = preload("res://tests/controls.gd")
const Main = preload("res://core/main.gd")
const Career = preload("res://core/career.gd")
const Prefs = preload("res://core/preferences.gd")
const Human = preload("res://input/human.gd")
const World = preload("res://simulation/world.gd")
const AI = preload("res://ai/opponent.gd")
const Recorder = preload("res://replay/recorder.gd")
var checks := 0
var errors := 0
func check(ok: bool,description: String) -> void:
	checks += 1
	if not ok:
		push_error(description)
		errors += 1
func _initialize() -> void:
	call_deferred("exercise")
func exercise() -> void:
	var prefs := Prefs.new()
	prefs.file = "user://integration.cfg"
	check(prefs.data.replays==1,"default instant replay")
	check(prefs.data.practice_info==0,"practice info hidden by default")
	check(prefs.data.coach_hand==0 and prefs.data.auto_roll==1,"right coach and automatic rotation by default")
	prefs.data.coach_hand = 1
	prefs.data.auto_roll = 0
	prefs.data.practice_info = 1
	prefs.data.replays = 0
	prefs.data.hand = 1
	prefs.data.auto_center = 1
	prefs.data.link_hand = 1
	prefs.data.sweep_sensitivity = 1.35
	prefs.data.sweep_speed = 1.2
	prefs.keys.forward = KEY_UP
	prefs.save()
	var recalled := Prefs.new()
	recalled.file = prefs.file
	recalled.read()
	check(recalled.data.hand==1 and recalled.data.auto_center and recalled.keys.forward==KEY_UP,"config roundtrip")
	check(recalled.data.replays==0,"replay opt-out survives relaunch")
	check(recalled.data.practice_info==1,"practice info opt-in survives relaunch")
	check(recalled.data.coach_hand==1 and recalled.data.auto_roll==0,"coach side and manual rotation persist")
	check(recalled.data.link_hand==1,"linked hand movement survives relaunch")
	check(is_equal_approx(recalled.data.sweep_sensitivity,1.35) and recalled.data.sensitivity==1.0,
			"sweep and aim sensitivities save independently")
	check(is_equal_approx(recalled.data.sweep_speed,1.2),"sweep speed survives relaunch")
	var w := World.new()
	for level in 6:
		var bot := AI.new(level,2,false)
		for i in 150:
			var before := w.b.center
			var c := bot.sample(i,w.b,w.a,0,60)
			check(before==w.b.center and c.extension<=1,"AI only produces inputs")
			if i<bot.delay: check(c.move==Vector2.ZERO,"perceptual latency")
	var frozen := Recorder.new().snapshot(w,null)
	var decoded: Dictionary = bytes_to_var(var_to_bytes(frozen))
	check(decoded.bodies[1].points==w.b.w.points,"snapshot roundtrip")
	var game := Main.new()
	game.prefs.file = "user://test-int-%d.cfg"%Time.get_ticks_usec()
	root.add_child(game)
	check(game.menu.page=="Welcome","fresh launch asks for profile")
	var titles := game.menu.column.find_children("*","Label",true,false)
	check(titles.any(func(label): return label.text=="Player Settings"),"onboarding uses the Player Settings title")
	var actions := game.menu.column.find_children("*","Button",true,false)
	check(not actions.any(func(button): return button.text.begins_with("Skip")),"no skip action on first launch")
	var field := game.menu.welcome.field
	check(field.text=="Another Unrated fencer" and field.has_focus() and field.caret_blink and field.is_editing(),"editable default name has a blinking caret")
	check(game.prefs.data.hand==0 and game.world.b.hand>0,"right hand is selected on first launch")
	game._input(Controls.key(KEY_ESCAPE))
	check(game.menu.page=="Welcome" and not game.prefs.introduced,"Escape cannot skip initial setup")
	field.text = "  "
	game.menu.welcome.submit(game.menu)
	check(game.menu.page=="Path" and game.prefs.player_name==Prefs.DEFAULT_NAME,"blank input uses the default name")
	game.menu.show_page("Welcome")
	game.menu.welcome.field.text = "  Zoë D’Arcy  "
	game.menu.welcome.preview_buttons.hand[1].pressed.emit()
	game.menu.welcome.preview_buttons.grip[1].pressed.emit()
	check(game.world.b.hand<0 and game.world.b.w.french,"left French preview")
	game.menu.welcome.submit(game.menu)
	var saved_profile = game.prefs.get_script().new()
	saved_profile.file = game.prefs.file
	saved_profile.read()
	check(game.menu.page=="Path" and saved_profile.player_name=="Zoë D’Arcy" and saved_profile.introduced and saved_profile.data.hand==1,"saved profile and first course selection")
	game.home()
	game.menu.settings("Home")
	for action in game.menu.column.find_children("*","Button",true,false):
		if action.text=="Replay introduction":
			action.pressed.emit()
			break
	check(game.menu.page=="Welcome" and game.prefs.data.hand==0 and game.world.b.hand>0,"Replay introduction starts right even after a left-handed save")
	check(game.menu.welcome.field.has_focus() and game.menu.welcome.field.caret_blink,"replayed name field has a blinking cursor")
	game._input(Controls.key(KEY_ESCAPE))
	check(game.menu.page=="Home" and game.prefs.data.hand==1 and game.world.b.hand<0,"cancel replay preserves existing hand and preview")
	game.menu.show_page("Profile")
	check(game.prefs.data.hand==1 and game.menu.welcome.preview_buttons.hand[1].text.begins_with("✓"),"editing the actual profile retains the preferred hand")
	game.menu.welcome.cancel(game.menu)
	game.prefs.data.hand = 0
	game.prefs.data.grip = 0
	game.home()
	check(game.menu.page=="Home","menu")
	# A circular rim projects to an ellipse in the first-person camera.
	# Measure the model itself in the blade frame.
	var vertices: PackedVector3Array = game.player.weapon.bowl.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var rim := PackedVector3Array()
	for p in vertices:
		if absf(Vector2(p.x,p.y).length()-0.067)<0.000001: rim.append(p)
	var spacing_error := 0.0
	for i in rim.size():
		spacing_error = maxf(spacing_error,absf(rim[i].distance_to(rim[i-1])-0.134*sin(PI/rim.size())))
	check(rim.size()>=64 and spacing_error<0.000001,"circular 134 mm rolled rim")
	check_glove(game.player.weapon)
	check_mask_lights(game)
	check_partner_switch(game)
	check_sparring(game)
	check_tutorial(game)
	game.start(0,0)
	var lower := InputEventMouseMotion.new()
	lower.screen_relative = Vector2(0,293)/game.human.sensitivity
	game._input(lower)
	for i in 120: game._physics_process(World.DT)
	var e := InputEventMouseButton.new()
	e.button_index = 1
	e.pressed = true
	game._input(e)
	for i in 180: game._physics_process(World.DT)
	check(game.world.drills.hits[0]==1,"practice mouse input")
	game.pause()
	var tick := game.world.tick
	game._physics_process(World.DT)
	check(game.world.tick==tick,"pause freezes world")
	game.resume()
	game.restart()
	check(game.world.tick==0,"reset")
	# Move the pad outside the running lane. A pad hit correctly brakes the run.
	game.world.drills.target.center.x += 2.
	# Hold across the leading footfall and release from the run.
	game.human.keys = Human.new().keys
	game._input(Controls.key(KEY_W))
	for i in 20: game._physics_process(World.DT)
	game._input(Controls.key(KEY_G))
	for i in 50: game._physics_process(World.DT)
	check(game.world.a.phase=="cross","G during advance reaches flèche crossover")
	game._input(Controls.key(KEY_W,false))
	for i in 200: game._physics_process(World.DT)
	check(game.world.a.phase=="sprint","held flèche runs after W is released")
	game._input(Controls.key(KEY_G,false))
	for i in 260: game._physics_process(World.DT)
	check(game.world.a.phase=="ready" and game.world.a.center.z< -1.1,"flèche run and brake")
	check_held_fleche(game)
	game.start(-1,0,0.,null,true)
	check(game.arena.gym.visible and game.ref.rules.goal==5,"short practice in the gym")
	game.ref.rules.score = [4,4]
	game.ref.rules.award(true,true)
	check(game.ref.rules.winner==-1 and game.ref.rules.score==[4,4],"short bout requires a single")
	game.ref.rules.award(true,false)
	check(game.ref.rules.winner==0,"first to five")
	game.restart()
	check(game.ref.rules.goal==5,"coach rematch keeps the format")
	game.start(-1,0)
	check(game.ref.rules.goal==15,"standard fencing still goes to 15")
	check(game.arena.stadium.visible and not game.arena.gym.visible
			and not game.opponent.jacket.material_override.get_shader_parameter("coach"),"bout restores stadium and whites")
	for i in 820: game._physics_process(World.DT)
	check(game.ref.phase=="Fence","command sequence")
	game.record.destination = "user://integration.epee"
	game.human.keys = Human.new().keys
	game.human.c.hand = Vector2(0.18,-0.08)
	game.human.c.wrist = Vector2(0.08,0.2)
	game.human.c.aim = Vector2(-0.3,0.92)
	game.human.c.roll = 0.4
	game._input(e)
	for i in 30: game._physics_process(World.DT)
	game.ref.rules.signal_hit(0,game.ref.elapsed_us)
	for i in 30: game._physics_process(World.DT)
	check(game.ref.phase=="Halt","touch starts automatic recovery")
	var move := InputEventMouseMotion.new()
	move.screen_relative = Vector2(180,-75)
	game._input(Controls.key(KEY_SHIFT))
	game._input(move)
	game._input(e)
	for i in 2400:
		game._physics_process(World.DT)
		if game.ref.phase=="Fence": break
	for i in 25: game._physics_process(World.DT)
	var weapon := game.world.a.w
	check(game.ref.phase=="Fence" and game.ref.rules.score==[1,0],"restart after a scored touch")
	check(weapon.offset.length()<0.001 and absf(weapon.extension-World.Command.GUARD_EXTENSION)<0.001 and absf(weapon.roll)<0.001,
			"hand, arm and roll stay at en garde after Allez")
	var line := weapon.tip()-weapon.guard
	check(rad_to_deg(atan2(line.y,-line.z))>20. and absf(weapon.palm.y-1.209)<.01,
			"raised point and relaxed hand persist into the next exchange")
	check(game.human.c.wrist==Vector2.ZERO and game.human.c.aim==World.Command.GUARD_AIM and game.human.down.is_empty(),
			"discard old aim, wrist and held buttons")
	game.ref.rules.score = [14,8]
	game.ref.rules.signal_hit(0,game.ref.elapsed_us)
	for i in 790: game._physics_process(World.DT)
	check(game.menu.page=="Results" and game.ref.rules.winner==0,"final touch and salute")
	game.restart()
	check(game.ref.rules.score==[0,0],"rematch")
	check_replays(game)
	check_polish(game)
	game.home()
	check(game.menu.page=="Home" and not game.active,"home")
	check_career(game)
	check_masks(game,false,false,"home clears the last touch")
	print(checks," integration assertions, ",errors," failures")
	DirAccess.remove_absolute(game.prefs.file)
	game.queue_free()
	await process_frame
	quit(int(errors>0))

func check_held_fleche(game: Main) -> void:
	game.start(0,0)
	game.world.drills.target.center.x += 2.
	var a := game.world.a
	var start := a.center
	var launches := 0
	var min_speed := INF
	var key := Controls.key(KEY_G)
	game._input(key)
	key.echo = true
	for tick in 600:
		if tick%12==0: game._input(key)
		if tick==330:
			check(a.phase=="sprint" and start.z-a.center.z>4. and min_speed>1.6,
					"held G keeps the head moving through the catch and repeated strides")
			game._input(Controls.key(KEY_G,false))
		var phase := a.phase
		var head: Vector3 = a.joints.head
		game._physics_process(World.DT)
		if tick==330: check(a.stop_requested or a.recovering_run,"releasing G requests braking on the next physics tick")
		if phase!="cross" and a.phase=="cross": launches += 1
		if tick<330 and tick>40:
			min_speed = minf(min_speed,(head.z-a.joints.head.z)/World.DT)
	check(not game.human.down.has("fleche") and launches==1 and a.phase=="ready",
			"G release finishes the attack without S and key repeat cannot relaunch")

func check_career(game: Main) -> void:
	var c := game.career
	check(c.rating==0 and c.recent.is_empty() and not FileAccess.file_exists(c.file),"solo, coach and tutorials leave the career untouched")
	menu_button(game,"Career")
	check(game.menu.page=="Career" and Career.title(c.public_rating())=="Unrated" and c.placements()==0,"fresh career starts with five placements left")
	menu_button(game,"Multiplayer")
	check(game.menu.lobby_view.rated,"rated lobby is the default")
	for mode in ["Friendly","Rated"]:
		for b in game.menu.column.find_children("*","Button",true,false):
			if b.text==mode:
				b.pressed.emit()
				break
		check(game.menu.lobby_view.rated==(mode=="Rated"),"host selects "+mode)
	check(Career.delta(1000,1000,true,5)==20 and Career.delta(1000,1400,true,5)==36 and Career.delta(1400,1000,true,5)==4,"normal equal, upset and expected wins")
	check(Career.delta(Career.MAX_RATING,1200,true,5)==0 and Career.delta(1,2000,false,5)==0,"ratings stop at the two endpoints")
	check(Career.delta(1000,1000,true,4)==40 and Career.delta(1000,1000,false,4)==-40,"fifth bout still uses accelerated Elo")
	var index := 0
	for letter in ["U","E","D","C","B","A"]:
		for suffix in ["V","IV","III","II","I"]:
			var start := Career.floor_for(index)
			check(Career.title(start)==letter+" "+suffix and Career.division(start-1)==index-1,"division boundary "+letter+" "+suffix)
			index += 1
	check(Career.title(Career.MAX_RATING)=="A I" and Career.title(899)=="U I" and Career.title(900)=="E V","open end and letter transition")
	for i in 5:
		c.record(1000,true,15,9)
		var saved := Career.new()
		saved.read(c.file)
		check(saved.placements()==i+1 and saved.rating==c.rating and saved.recent==c.recent,"placement and history survive restart "+str(i+1))
		if i<4:
			check(saved.public_rating()==0 and saved.peak==0 and not Career.progress(saved.rating,i+1).contains(str(c.rating)),"no early Elo or peak reveal")
		else:
			check(saved.public_rating()==c.rating and saved.peak==c.rating,"rank revealed at the end of the fifth bout")
	var placed := c.rating
	var change := c.record(1000,false,8,15)
	check(change==Career.delta(placed,1000,false,5) and c.placements()==5,"normal adjustment starts on bout six")
	game.menu.show_page("Career")
	check(c.recent.size()==5 and c.peak>c.rating and c.recent[0][4]<0 and not c.unsaved,"history rolls over and peak survives a loss")
	menu_button(game,"Back")
	game.menu.show_page("Profile")
	game.menu.welcome.field.text = "Changed name"
	game.menu.welcome.submit(game.menu)
	var restored := Career.new()
	restored.read(c.file)
	check(restored.rating==c.rating and restored.peak==c.peak and restored.recent==c.recent,"editing the profile preserves rank and history on disk")
	check(restored.scored==83 and restored.conceded==60 and restored.wins==5 and restored.losses==1,"career totals survive beyond the recent five")
	DirAccess.remove_absolute(c.file)

func check_polish(game: Main) -> void:
	var prefs := game.prefs
	game.home()
	game.menu.settings("Home")
	game.menu.show_page("Controls")
	prefs.keys = Human.new().keys
	game.menu.listen("forward",game.menu.column.find_children("*","Button",true,false)[0])
	game.menu.capture(Controls.key(KEY_S))
	check(game.menu.page=="Swap" and prefs.keys.forward==KEY_W,"key conflict is reversible")
	game.menu.confirm_swap()
	check(prefs.keys.forward==KEY_S and prefs.keys.back==KEY_W,"confirmed swap keeps both bindings")
	game.menu.restore_controls()
	check(prefs.keys.forward==KEY_W and prefs.keys.back==KEY_S,"restore factory controls")
	for hard in [true,false]:
		prefs.data.hand = int(hard)
		prefs.data.grip = int(hard)
		prefs.keys.forward = KEY_UP
		game.start_tutorial(hard,2)
		game.open_lesson(3)
		game.home()
		var profile := Prefs.new()
		profile.file = prefs.file
		profile.read()
		var course := int(hard)
		check(profile.introduced and profile.player_name=="Zoë D’Arcy" and profile.data.hand==course and profile.keys.forward==KEY_UP,"reload local name, hand, grip and control")
		check(profile.current_course==course and profile.cursor[course]==3 and profile.skipped[course].has(2) and profile.passed==prefs.passed,"reload lesson cursor, skips and passes")
		game.resume_course(hard)
		check(game.tutorial.index==3 and game.world.tick==0 and game.world.a.w.french==hard,"resume either course in a clean stance")
	game.prefs.data.replays = 1
	game.start(-1,0,1.,null,true)
	game.record.recording = false
	game.bot = AI.new(0,1,false)
	game.ref.rules.score = [0,4]
	game.ref.enter("Fence",.5,"Allez !")
	game.last_call = game.ref.sequence
	game.human.c.aim = Vector2(.75,.9)
	for tick in 4300:
		game._physics_process(World.DT)
		if game.ref.phase=="Finished": break
	check(game.ref.phase=="Finished" and game.ref.singles==[0,1] and game.ref.targets[1]>=0 and not game.overlay.visible,"deciding target, awarded singles and clean result screen")
	game.watch_final()
	check(game.review.playing and game.final_review and game.active,"watch the final touch from the results screen")
	game._input(Controls.key(KEY_ENTER))
	check(game.menu.page=="Results" and not game.active and game.ref.rules.score==[0,5] and not game.overlay.visible,"skip back to unchanged results")
	game.watch_final()
	for i in 1200: game._physics_process(World.DT)
	check(game.menu.page=="Results" and not game.active and game.ref.rules.score==[0,5] and not game.overlay.visible,"repeat final replay and return automatically")
	game.restart()
	check(game.ref.rules.goal==5 and game.ref.singles==[0,0] and game.review.last_tick<0,"rematch clears last touch and statistics")

func check_partner_switch(game: Main) -> void:
	var saved := game.prefs.keys
	var previous := game.prefs.data.duplicate()
	game.prefs.data.hand = 1
	game.prefs.data.coach_hand = 0
	game.prefs.keys = Human.new().keys
	game.start(World.Drills.ATTACK,0)
	check(game.arena.gym.visible and not game.arena.stadium.visible
			and game.opponent.jacket.material_override.get_shader_parameter("coach")
			and not game.player.jacket.material_override.get_shader_parameter("coach"),"only the practice coach wears black")
	var hand := game.world.a.hand
	var french := game.world.a.w.french
	check(game.world.b.hand>0 and hand<0,"Attack opens against a right-handed coach for a lefty")
	for i in 365: game._physics_process(World.DT)
	game._process(World.DT)
	var previous_hits := game.world.drills.hits.duplicate()
	game._input(Controls.key(KEY_H))
	game._input(Controls.key(KEY_H,false))
	var w := game.world
	check(w.b.hand<0 and w.b.w.handed<0 and w.drills.partner_hand<0,
			"practice shortcut switches the arm, weapon and incoming line")
	check(w.a.hand==hand and w.a.w.french==french and not w.b.w.french and w.drills.hits==previous_hits,
			"hand switch keeps kit and practice scores")
	check(game.active and w.tick==0 and w.drills.blade_distance<0 and game.overlay.trail.is_empty()
			and not w.drills.touch_received,"fresh repetition after changing hand")
	check_masks(game,false,false,"changing the practice opponent hand clears both lights")
	game._input(Controls.key(KEY_T))
	check(game.world.b.hand<0 and game.world.drills.hits==[0,0],"reset keeps the chosen hand")
	game.pause()
	for item in game.menu.column.get_children():
		if item is Button and item.text.begins_with("Switch coach"):
			item.pressed.emit()
			break
	check(game.active and game.world.b.hand>0,"pause button changes coach hand and resumes")
	for mode in [2,3,4,5]:
		game.prefs.data.coach_hand = 1
		game.start(mode,0)
		check(game.world.b.hand<0,"saved coach side for "+World.Drills.NAMES[mode])
		game._input(Controls.key(KEY_H))
		check(game.world.b.hand>0 and game.world.a.hand<0,"switch partner independently in "+World.Drills.NAMES[mode])
	game.start(-1,0)
	var bout := game.world
	game._input(Controls.key(KEY_H))
	check(bout==game.world,"hand switch never changes a competition opponent")
	game.prefs.keys = saved
	game.prefs.data = previous

func check_sparring(game: Main) -> void:
	var previous := game.prefs.data.duplicate()
	game.prefs.data.hand = 1
	game.prefs.data.grip = 0
	game.start(World.Drills.SPARRING,5,-1.)
	# Reproduce the advancing opponent that drove an idle lefty off the end.
	var w := World.new(World.Drills.SPARRING,-1.,false,-1.)
	game.world = w
	var bot := AI.new(5,9,false)
	game.bot = bot
	var start := w.a.center
	var motion := InputEventMouseMotion.new()
	motion.screen_relative = Vector2(0,.43)/(.0014*game.human.sensitivity)
	game._input(motion)
	game._input(Controls.mouse(1))
	for i in 3600:
		game._physics_process(World.DT)
		if w.drills.halt_reason: break
	check(w.drills.halt_reason=="Blade pressure" and w.a.center.is_equal_approx(start),
			"seeded free sparring cannot drag a stationary player off the strip")
	var tick := w.tick
	game.pause()
	for i in 240: game._physics_process(World.DT)
	check(game.world==w and w.tick==tick,"pause suspends a sparring break")
	game.resume()
	for i in 240:
		game._physics_process(World.DT)
		if game.world!=w: break
	var fresh := game.world
	check(fresh!=w and fresh.a.center.is_equal_approx(start) and fresh.b.center.is_equal_approx(-start)
			and fresh.a.hand==w.a.hand and fresh.b.hand==w.b.hand and fresh.b.w.french==w.b.w.french
			and fresh.drills.hits==w.drills.hits and fresh.a.load_state.value==w.a.load_state.value,
			"sparring restarts on guard with the same athletes, fatigue and practice counts")
	check(game.bot==bot and bot.history.is_empty() and game.human.down.is_empty()
			and game.human.c.extension==World.Command.GUARD_EXTENSION and game.overlay.trail.is_empty(),
			"no stale movement, perception or contact trail after the break")
	game.prefs.data = previous

func check_masks(game: Main,red: bool,green: bool,label: String) -> void:
	var player_color := game.overlay.RED if red else Color.BLACK
	var opponent_color := game.overlay.GREEN if green else Color.BLACK
	check(game.player.hood.signal_color==player_color and game.opponent.hood.signal_color==opponent_color
			and game.arena.lamps[0].material_override.emission_enabled==red
			and game.arena.lamps[1].material_override.emission_enabled==green,label)

func check_mask_lights(game: Main) -> void:
	game.start(-1,0)
	var box := game.ref.rules
	box.signal_hit(0,0)
	box.signal_hit(1,box.WINDOW+1)
	game._process(World.DT)
	check_masks(game,true,false,"out-of-window touch cannot light the other mask")
	box.annul(0)
	game._process(World.DT)
	check_masks(game,false,false,"annulment extinguishes the mask")
	game.restart()
	box = game.ref.rules
	box.score = [14,14]
	box.signal_hit(1,0)
	box.signal_hit(0,box.WINDOW)
	box.decide()
	game._process(World.DT)
	check_masks(game,true,true,"both masks light for a double without an awarded point")
	game.start(World.Drills.ATTACK,0)
	check_masks(game,false,false,"restart clears both lights")
	for i in 400:
		game._physics_process(World.DT)
		if game.world.hits[1]>=0: break
	game._process(World.DT)
	check_masks(game,false,true,"practice touch lights the attacking partner's mask")
	for i in 90: game._physics_process(World.DT)
	game._process(World.DT)
	check_masks(game,false,false,"practice light expires with the post")

# The palm and guard stay fixed to the weapon while the far end of the
# glove follows the forearm, even when the hand's basis is reflected.
func check_glove(view) -> void:
	for hand in [-1.,1.]:
		for french in [true,false]:
			var actor := World.new(2,hand,french).a
			var w := actor.w
			var elbow: Vector3 = actor.joints.elbow
			var glove: Node3D = view.glove
			var worst := 0.
			for i in range(-15,16):
				w.roll = .1*i
				w.update_frame()
				view.update(w,elbow)
				var q: Vector4 = glove.leather.get_shader_parameter("bend")
				var bend := Quaternion(q.x,q.y,q.z,q.w)
				var cuff := glove.transform*(bend*(Vector3.BACK*.225))
				var expected := w.palm+(elbow-w.palm).normalized()*.225
				worst = maxf(worst,cuff.distance_to(expected))
				worst = maxf(worst,glove.position.distance_to(w.palm))
				worst = maxf(worst,view.bowl.position.distance_to(w.guard))
			check(worst<.0001,"hand, cuff and guard across roll, hand %s French %s"%[hand,french])

func check_replays(game: Main) -> void:
	game.prefs.keys = Human.new().keys
	for outcome in ["skip","automatic","disable","disabled"]:
		game.prefs.data.replays = int(outcome!="disabled")
		game.start(-1,0)
		game.world = World.new()
		game.bot = AI.new(0,1,false)
		game.ref.enter("Fence",.5,"Allez !")
		game.last_call = game.ref.sequence
		game.human.c.aim = Vector2(.75,.9)
		for i in 2100:
			game._physics_process(World.DT)
			if game.ref.phase=="Decision": break
		check(game.ref.rules.score==[0,1],"physical opponent touch reaches decision")
		var clip := game.review
		if outcome=="disabled":
			game._process(World.DT)
			check_masks(game,false,true,"live touch lights the opponent with replay disabled")
			check(not clip.playing and clip.first_tick<0 and not game.review_ui.visible,"disabled skips capture and presentation")
			continue
		check(clip.playing and game.review_ui.visible and not game.overlay.visible,"review replaces first-person HUD")
		if not clip.playing: return
		game._process(1./60.)
		check_masks(game,false,false,"review rewinds both mask lights")
		var tick := game.world.tick
		var time := game.ref.rules.remaining
		var commands := game.record.history.size()
		check(game.player.hood.visible and game.player.jacket.visible and not game.arena.signals.visible,
				"referee sees both fencers without a scoring post in front")
		game._input(Controls.key(KEY_G))
		for i in 45: game._physics_process(World.DT)
		check(not game.human.c.fleche and game.human.down.is_empty(),"ignore fencing input during replay")
		var at := clip.tick
		game.pause()
		game._physics_process(World.DT)
		check(clip.tick==at and not game.review_ui.visible,"pause freezes replay")
		if outcome=="disable":
			game.prefs.data.replays = 0
			game.configure()
		game.resume()
		if outcome=="skip":
			game._input(Controls.key(KEY_ENTER))
		elif outcome=="automatic":
			for i in 500:
				if clip.tick==clip.last_tick: break
				game._physics_process(World.DT)
			game._process(World.DT)
			check_masks(game,false,true,"opponent mask lights at recorded switch closure")
			for i in 900:
				game._physics_process(World.DT)
				if not clip.playing: break
		check(not clip.playing and game.overlay.visible and not game.review_ui.visible,"return from replay by "+outcome)
		game._process(World.DT)
		check_masks(game,false,true,"decision restores the live mask lights")
		check(not game.player.hood.visible and not game.player.jacket.visible and game.arena.signals.visible
				and is_equal_approx(game.camera.fov,game.prefs.data.fov),"restore live camera and first-person kit")
		check(game.ref.phase=="Decision" and game.world.tick==tick and game.ref.rules.remaining==time
				and game.record.history.size()==commands,"world, bout clock and recording frozen through replay")
		for i in 2600:
			game._physics_process(World.DT)
			if game.ref.phase=="Fence": break
		check(game.ref.phase=="Fence" and game.ref.rules.score==[0,1] and clip.first_tick<0,
				"next exchange starts once with a fresh buffer")
		game._process(World.DT)
		check_masks(game,false,false,"next exchange starts with both masks dark")

func menu_button(game: Main,prefix: String) -> void:
	for item in game.menu.column.get_children():
		if item is Button and item.text.begins_with(prefix):
			item.pressed.emit()
			return
	check(false,"missing button "+prefix)

func check_tutorial(game: Main) -> void:
	var prefs := game.prefs
	var saved := prefs.keys
	var previous := prefs.data.duplicate()
	prefs.keys = Human.new().keys
	prefs.data.hand = 1
	prefs.data.grip = 1
	prefs.data.coach_hand = 0
	prefs.data.auto_roll = 1
	prefs.data.auto_center = 1
	game.home()
	menu_button(game,"Tutorial")
	menu_button(game,"Basic")
	check(game.tutorial.index==0 and game.active and game.target.visible,"Basic opens in point control")
	for i in 330: game._physics_process(World.DT)
	game._input(Controls.key(KEY_ENTER))
	check(game.tutorial.index==0 and not game.tutorial.done,"no timeout or early continue")
	var motion := InputEventMouseMotion.new()
	motion.screen_relative = Vector2(0,293)/game.human.sensitivity
	game._input(motion)
	for i in 180: game._physics_process(World.DT)
	var tick := game.world.tick
	for i in 120: game._physics_process(World.DT)
	check(game.tutorial.done and tick==game.world.tick,"success freezes for review")
	game.pause()
	for i in 400: game._physics_process(World.DT)
	check(game.tutorial.index==0,"pause also suspends automatic progression")
	game.resume()
	for i in 240: game._physics_process(World.DT)
	check(game.tutorial.index==1 and game.tutorial.passed.size()==1,"advance automatically after passing")
	game._input(Controls.key(KEY_RIGHT))
	check(game.tutorial.index==2 and not game.tutorial.passed.has(1),"skip gives no credit")
	game._input(Controls.key(KEY_LEFT))
	check(game.tutorial.index==1 and game.human.c.aim==game.Command.GUARD_AIM,"previous with fresh stance")
	game._input(Controls.key(KEY_T))
	check(game.world.tick==0 and game.tutorial.passed.has(0),"retry preserves completed lessons")
	game.pause()
	menu_button(game,"Previous drill")
	check(game.active and game.tutorial.index==0,"pause menu previous")
	game.pause()
	menu_button(game,"Skip drill")
	check(game.active and game.tutorial.index==1,"pause menu skip")
	game.pause()
	menu_button(game,"Choose a drill")
	check(game.menu.page=="Lessons","drill index")
	game._input(Controls.key(KEY_ESCAPE))
	check(game.menu.page=="Pause" and not game.active,"exit picker back to pause")
	menu_button(game,"Change course")
	menu_button(game,"Advanced")
	check(game.tutorial.advanced and game.tutorial.passed.is_empty(),"advanced starts a separate course")
	game.open_lesson(game.tutorial.lessons.find("Quarte"))
	var w := game.world
	check(w.b.hand>0 and w.a.hand<0 and game.human.auto_roll,"coach is independent of the left-handed learner")
	game._input(Controls.key(KEY_H))
	check(game.world!=w and game.world.b.hand<0 and game.world.a.w.french,"switch restarts current lesson with selected kit")
	game.restart()
	w = game.world
	check(w.b.hand<0 and game.tutorial.title=="Quarte" and prefs.data.coach_hand==0,"course override survives retry without changing default")
	check(not game.human.auto_center and prefs.data.auto_center==1,"hold position only for guided setup")
	game.pause()
	game._physics_process(World.DT)
	check(w.tick==0 and not game.overlay.visible,"paused lesson")
	game.resume()
	game.open_lesson(game.tutorial.lessons.size()-1)
	game._input(Controls.key(KEY_RIGHT))
	check(game.menu.page=="Summary" and not game.active and game.tutorial.passed.is_empty(),"review after final skip")
	game.start_tutorial(false,game.Tutorial.BASIC.find("Flèche"))
	game._input(Controls.mouse(MOUSE_BUTTON_LEFT))
	for i in 95: game._physics_process(World.DT)
	game._input(Controls.key(KEY_G))
	for i in 50: game._physics_process(World.DT)
	game._input(Controls.key(KEY_G,false))
	for i in 10: game._physics_process(World.DT)
	check(game.tutorial.failure!="" and not game.tutorial.done,"early G release cannot satisfy the guided hold")
	game.start_tutorial(false,game.Tutorial.BASIC.size()-1)
	game._input(Controls.mouse(MOUSE_BUTTON_LEFT))
	for i in 95: game._physics_process(World.DT)
	game._input(Controls.key(KEY_D))
	game._input(Controls.key(KEY_G))
	for i in 800:
		if i==480: game._input(Controls.key(KEY_G,false))
		if i==154: game._input(Controls.key(KEY_D,false))
		game._physics_process(World.DT)
	check(game.menu.page=="Summary" and not game.active and game.tutorial.passed.has(game.tutorial.index),
			"passing the last drill automatically opens the course review")
	prefs.keys.forward = KEY_RIGHT
	game.start_tutorial(false,7)
	game._input(Controls.key(KEY_RIGHT))
	game._physics_process(World.DT)
	check(game.tutorial.index==7 and game.world.a.phase=="step" and game.overlay.coach_keys.forward==game.menu.key_name(KEY_RIGHT),
			"navigation yields to remapped footwork and hints")
	game.start(World.Drills.ATTACK,0)
	check(not game.tutorial and game.human.auto_center,"ordinary practice restores control preferences")
	game.home()
	check(not game.tutorial and game.menu.page=="Home","exit tutorial")
	prefs.keys = saved
	prefs.data = previous
	game.configure()
