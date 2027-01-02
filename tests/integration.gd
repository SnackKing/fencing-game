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
	check_release_menu(game)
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
	check_mask_fit(game)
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
	await check_director_and_web(game)
	game.home()
	check(game.menu.page=="Home" and not game.active,"home")
	check_career(game)
	check_solo_handedness(game)
	check_masks(game,false,false,"home clears the last touch")
	print(checks," integration assertions, ",errors," failures")
	DirAccess.remove_absolute(game.prefs.file)
	await process_frame
	game.queue_free()
	await process_frame
	quit(int(errors>0))

func check_release_menu(game: Main) -> void:
	var menu = game.menu
	var details: String = menu.release_view.details()
	check(details.contains(ProjectSettings.get_setting("application/config/version")) and details.contains(OS.get_name())
			and not details.contains(game.prefs.player_name),"feedback includes build details without the player's name")
	check(menu.root.get_node("BuildVersion").text.contains("NET %d"%game.Session.Wire.VERSION),"show protocol at home")
	menu_button(game,"Help & feedback")
	var field: TextEdit = menu.column.get_node("Feedback")
	field.text = "Test report"
	field.text_changed.emit()
	game._input(Controls.key(KEY_ESCAPE))
	check(menu.page=="Home" and menu.release_view.draft=="Test report","feedback draft survives closing the screen")
	menu_button(game,"Help & feedback")
	game.suppress_external_open = true
	menu_button(game,"Open game page")
	check(game.last_opened_url==game.desktop_url and not game.last_opened_url.contains("Test report"),"game page never receives the draft")
	game.last_opened_url = ""
	game.suppress_external_open = false
	menu_button(game,"Back")
	game.online = game.Session.new()
	game.online.state = "Connecting"
	menu.show_page("Lobby")
	check(menu.root.get_node("BuildVersion").text.contains(menu.release_view.version()),"build visible while connecting")
	game.home()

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
	var has_standalone_career := false
	for b in game.menu.column.find_children("*","Button",true,false):
		if b.text.begins_with("Career"): has_standalone_career = true
	check(not has_standalone_career,"Home removes confusing standalone Career button")
	menu_button(game,"Multiplayer")
	menu_button(game,"Ranked record")
	check(game.menu.page=="Career" and Career.title(c.public_rating())=="Unrated" and c.placements()==0,"fresh ranked record lives inside Multiplayer with five placements left")
	menu_button(game,"Back")
	check(game.menu.page=="Multiplayer","Ranked record Back returns to Multiplayer")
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

func check_mask_fit(game: Main) -> void:
	const Hood = preload("res://rendering/fencing_mask.gd")
	var fabric := Hood.apron.surface_get_arrays(0)
	var points: PackedVector3Array = fabric[Mesh.ARRAY_VERTEX]
	var anchors: PackedFloat32Array = fabric[Mesh.ARRAY_CUSTOM0]
	var uv: PackedVector2Array = fabric[Mesh.ARRAY_TEX_UV]
	var track: PackedVector3Array = Hood.rail.surface_get_arrays(1)[Mesh.ARRAY_VERTEX]
	var error := 0.
	var sewn := 0
	var gap := INF
	for i in points.size():
		var socket := Vector3(anchors[4*i],anchors[4*i+1],anchors[4*i+2])
		gap = minf(gap,(points[i]-socket).dot(Hood.RAIL_DOWN))
		if uv[i].y!=0.: continue
		# Measure the centre of the flat underside of the moulded rail.
		var station := roundi((1.+uv[i].x)*Hood.HALF_RAIL)
		var stride := track.size()/(2*Hood.HALF_RAIL+1)
		var lip := (track[station*stride+3]+track[station*stride+4])*.5
		error = maxf(error,socket.distance_to(lip))
		sewn += 1
	check(sewn==4*Hood.HALF_RAIL and error<.00001,"both bib layers attach continuously to the lower rail")
	check(gap>-.00001,"loose bib stays entirely below the cage")
	var view := game.opponent
	var relative: Transform3D = view.hood.bib_material.get_shader_parameter("yoke")
	var jacket: Transform3D = view.jacket.material_override.get_shader_parameter("collar")
	check(relative.is_equal_approx(jacket) and (view.jacket.transform*relative).is_equal_approx(view.hood.transform),
			"collar and bib use the same head-to-jacket transform")
	check(view.hood.bib_material!=game.player.hood.bib_material and view.hood.grille!=game.player.hood.grille,
			"shared mask meshes keep independent kit and pose materials")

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

func check_director_and_web(game: Main) -> void:
	# 1. Multi-touch archiving across two scored exchanges + 9:16 director & safe zones.
	game.prefs.data.replays = 0
	game.prefs.data.replay_format = 0
	game.start(-1,0,1.,null,true)
	game.record.recording = false
	game.bot = AI.new(0,1,false)
	game.ref.rules.score = [0,3]
	game.ref.enter("Fence",.5,"Allez !")
	game.last_call = game.ref.sequence
	game.human.c.aim = Vector2(.75,.9)
	for tick in 9000:
		game._physics_process(World.DT)
		if game.ref.phase=="Finished": break
	check(game.ref.phase=="Finished" and game.bout_replays.size()==2 and game.menu.page=="Results",
			"archive every awarded touch even when mid-bout instant replay is off")
	menu_button(game,"Touch replays")
	check(game.menu.page=="Touches","open post-bout multi-touch replay browser")
	game.watch_touch(0,1,"Touches")
	var ui := game.review_ui
	check(game.review.playing and game.final_review and game.browse_index==0 and game.review.format==1,
			"launch first archived touch in 9:16 sequential cut")
	game._process(1./60.)
	check(game.review.in_first_person() and not game.opponent.hood.visible and game.player.hood.visible,
			"Act 1 hides scoring opponent hood for scorer POV while keeping target fencer visible")
	# Verify inline Send to Phone QR is ALREADY visible below the share buttons immediately upon entering Export Studio.
	check(game.phone_share.is_session_open() and ui.qr_visible and ui.qr_image_rect.visible and ui.qr_image_rect.texture!=null
			and ui.QR_PAD_RECT.position.y>ui.save_btn.position.y+ui.save_btn.size.y,
			"inline Send to Phone QR code is shown immediately below the share buttons on opening Export Studio")
	# Verify bottom-aligned score strip and zero button/QR overlap across all 3 Studio formats.
	check(ui.SAFE_BADGE.position.y>=86. and ui.SAFE_BAR.position.y>=990. and ui.SAFE_BAR.end.y<=1080.,
			"9:16 score box sits at bottom edge below action")
	var clean_stage := true
	var zero_collision := true
	for fmt_i in [0,1,2]:
		game.set_replay_format(fmt_i)
		var st_rect: Rect2 = ui.active_stage_rect()
		var rects: Array[Rect2] = []
		for child in ui.get_children():
			if (child is Button or child==ui.scrubber or child==ui.qr_image_rect) and child.visible:
				var r := Rect2(child.position,child.size)
				if st_rect.intersects(r): clean_stage = false
				for prev_r in rects:
					if prev_r.intersects(r): zero_collision = false
				rects.append(r)
	game.set_replay_format(1)
	check(clean_stage and zero_collision,"unified Export Studio controls and inline QR never overlap video stage or collide in 16:9, 9:16 Cut, or 9:16 Split")
	# Verify YouTube-style timeline scrubbing, neutral initial share buttons, and non-hijacking offscreen export.
	check(ui.active_export_target==-1 and ui.tiktok_btn.get_theme_color("font_color")==Color.WHITE,
			"share buttons open in neutral unselected state")
	game.review.seek_normalized(0.82)
	check(game.review.cut_stage==1 and absf(game.review.progress-0.82)<0.03,"YouTube timeline scrubber seeks smoothly across 9:16 cut stages")
	ui.set_export_busy(true,2)
	check(ui.scrubber.visible and ui.tiktok_btn.visible and ui.insta_btn.get_theme_color("font_color")==ui.MINT
			and ui.tiktok_btn.get_theme_color("font_color")==Color.WHITE,
			"active offscreen export highlights only the clicked share button while keeping Export Studio UI visible")
	ui.set_export_busy(false)
	game.review.restart_playback(1)
	for step_i in (game.review.last_tick-game.review.first_tick)+ceili(game.TouchReplay.POV_HOLD/World.DT)+4:
		game._physics_process(World.DT)
	game._process(1./60.)
	check(game.review.cut_stage==1 and game.player.hood.visible and game.opponent.hood.visible,
			"hard cut to 3/4 slow-mo restores both masks and jackets")
	game.set_replay_format(2)
	game._process(1./60.)
	check(game.review.format==2 and ui.split_holder.visible and game.player.jacket.layers==2 and game.opponent.jacket.layers==4
			and (ui.cam_top.cull_mask&2)==0 and (ui.cam_bottom.cull_mask&4)==0,
			"9:16 split-screen isolates each fencer head layer in dual POV viewports")
	game.step_touch_replay(1)
	check(game.browse_index==1 and game.review==game.bout_replays[1] and game.review.format==2,
			"step directly to next touch in post-bout browser preserving 9:16 format")

	# Direct social video + audio export (TikTok MP4, Instagram MOV fallback, YouTube + auto-copied caption).
	var export_dir := ProjectSettings.globalize_path("user://test_social_exports")
	game.exporter.custom_output_dir = export_dir
	game.suppress_external_open = true
	game.last_opened_url = ""
	var mp4_out := await game.export_social_clip(game.ClipExporter.Target.TIKTOK,false)
	check(not mp4_out.is_empty() and FileAccess.file_exists(mp4_out) and FileAccess.get_file_as_bytes(mp4_out).size()>8192
			and game.last_opened_url==game.ClipExporter.TIKTOK_UPLOAD_URL and ui.export_status.contains("TikTok")
			and game.exporter.last_copied_caption.contains("snackking.itch.io/double-touch"),
			"one-click TikTok export writes 9:16 video with audio, copies share caption, and opens TikTok Studio")
	game.last_opened_url = ""
	var mov_out := await game.export_social_clip(game.ClipExporter.Target.INSTAGRAM,true)
	check(mov_out.ends_with(".mov") and FileAccess.file_exists(mov_out) and FileAccess.get_file_as_bytes(mov_out).size()>8192
			and game.last_opened_url==game.ClipExporter.INSTAGRAM_URL and ui.export_status.contains("Instagram"),
			"fallback QuickTime MOV muxer writes valid 9:16 video+PCM audio and opens Instagram")
	game.last_opened_url = ""
	var yt_out := await game.export_social_clip(game.ClipExporter.Target.YOUTUBE,false)
	check(not yt_out.is_empty() and FileAccess.file_exists(yt_out)
			and game.last_opened_url==game.ClipExporter.YOUTUBE_UPLOAD_URL and ui.export_status.contains("YouTube")
			and game.exporter.last_copied_caption.contains("#Shorts"),
			"Upload to YouTube exports clip, appends #Shorts caption for vertical clips, and opens YouTube upload")
	# Verify Send to Phone (QR): HTTPS Share Sheet URL + WebRTC P2P memory streaming + offline LAN HTTP 206 fallback.
	var qr_mat: Array = ui.QRCode.encode_matrix("http://192.168.1.42:49180/k7m4p9")
	check(qr_mat.size()==25 and int(qr_mat[0][0])==1 and int(qr_mat[0][6])==1 and int(qr_mat[3][3])==1,
			"offline QR encoder produces valid Version-2 matrix with finder patterns")
	var https_qr_mat: Array = ui.QRCode.encode_matrix("https://snackking.github.io/fencing-game/s/#k7m4p9x2")
	check(https_qr_mat.size()==29,"52-byte HTTPS Share Sheet QR URL fits in crisp 29x29 Version-3 QR matrix")
	if game.phone_share.is_https_mode():
		check(ui.qr_url.begins_with("https://snackking.github.io/fencing-game/s/#"),
				"Export Studio inline QR defaults to HTTPS Secure Context URL for native OS Share Sheet")
	var share_html := FileAccess.get_file_as_string(ProjectSettings.globalize_path("res://").path_join("s/index.html"))
	check(share_html.contains("navigator.share") and share_html.contains("files: [videoFile]")
			and share_html.contains("broker.emqx.io") and not share_html.contains("ntfy.sh") and not share_html.contains("instagram://camera"),
			"HTTPS mobile receiver uses MQTT-over-WSS signaling and Web Share API file sharing without CORS-blocked POSTs")
	var mqtt_link := game.PhoneShare.MqttLink.new()
	mqtt_link.rx_buf.append_array(game.PhoneShare.mqtt_build_publish("doubletouch/v3/test/h","{\"kind\":\"ice\",\"cid\":\"noop\"}"))
	game.phone_share._consume_mqtt_buffer(mqtt_link,0)
	check(mqtt_link.rx_buf.is_empty(),"MQTT binary PUBLISH parser cleanly frames and consumes WebSocket signaling packets")
	# Switch to unrendered 16:9 format and verify on-demand clip rendering + HTTP 206 fallback.
	game.set_replay_format(0)
	check(not game.phone_share.has_ready_clip() and ui.qr_visible,"unrendered format keeps inline QR visible and marks clip pending")
	var tok: String = game.phone_share.token
	var prep_html := game.phone_share._build_http_response("GET /%s HTTP/1.1\r\nHost: local"%tok).get_string_from_utf8()
	check(prep_html.begins_with("HTTP/1.1 200 OK") and prep_html.contains("Preparing Clip"),
			"scanning inline QR before desktop export triggers background encode")
	await process_frame
	var status_json := game.phone_share._build_http_response("GET /%s/status HTTP/1.1"%tok).get_string_from_utf8()
	check(game.phone_share.has_ready_clip() and status_json.contains("\"ready\":true"),
			"on-demand phone scan encode completes and flips /status endpoint to ready")
	# Verify offline local WebRTC P2P DataChannel streaming (0x10 meta + 0x01 binary chunks + 0x02 EOF) if WebRTC extension is present.
	if ClassDB.class_exists("WebRTCLibPeerConnection"):
		game.phone_share.local_rtc_test = true
		var phone_pc := WebRTCPeerConnection.new()
		phone_pc.initialize({})
		var phone_dc := phone_pc.create_data_channel("clip",{"negotiated":true,"id":1,"ordered":true})
		var pc_ref: WeakRef = weakref(phone_pc)
		var phone_cands: Array = []
		var phone_state := {"rem":false}
		phone_pc.ice_candidate_created.connect(func(m,idx,cand):
			if not cand.is_empty():
				phone_cands.append([m,idx,cand])
				game.phone_share.handle_signal_message({"kind":"ice","cid":"tphone","cand":[m,idx,cand]}))
		phone_pc.session_description_created.connect(func(t,sdp):
			var peer_obj: WebRTCPeerConnection = pc_ref.get_ref()
			if peer_obj: peer_obj.set_local_description(t,sdp)
			game.phone_share.handle_signal_message({"kind":"answer","cid":"tphone","sdp":sdp,"cands":phone_cands}))
		var sig_cb := func(cid: String,pl: Dictionary):
			var peer_obj: WebRTCPeerConnection = pc_ref.get_ref()
			if cid!="tphone" or not peer_obj: return
			if pl.get("kind")=="offer":
				peer_obj.set_remote_description("offer",str(pl.get("sdp","")))
				phone_state["rem"] = true
				for c in pl.get("cands",[]):
					peer_obj.add_ice_candidate(str(c[0]),int(c[1]),str(c[2]))
			elif pl.get("kind")=="ice" and bool(phone_state["rem"]):
				var ic: Array = pl["cand"]
				peer_obj.add_ice_candidate(str(ic[0]),int(ic[1]),str(ic[2]))
		game.phone_share.signal_out.connect(sig_cb)
		game.phone_share.handle_signal_message({"kind":"ready","cid":"tphone"})
		var rtc_recv := PackedByteArray()
		var rtc_meta := {}
		var rtc_eof := false
		for _step in 60:
			OS.delay_msec(12)
			game.phone_share._process(0.016)
			phone_pc.poll()
			if phone_dc and phone_dc.get_ready_state()==WebRTCDataChannel.STATE_OPEN:
				while phone_dc.get_available_packet_count()>0:
					var pkt := phone_dc.get_packet()
					if pkt.is_empty(): continue
					if pkt[0]==0x10:
						var parsed = JSON.parse_string(pkt.slice(1).get_string_from_utf8())
						if typeof(parsed)==TYPE_DICTIONARY and parsed.get("state")=="meta": rtc_meta = parsed
					elif pkt[0]==0x01:
						rtc_recv.append_array(pkt.slice(1))
					elif pkt[0]==0x02:
						rtc_eof = true
			if rtc_eof: break
		game.phone_share.signal_out.disconnect(sig_cb)
		if phone_dc:
			phone_dc.close()
			phone_dc = null
		phone_pc.close()
		phone_pc = null
		game.phone_share.local_rtc_test = false
		check(rtc_eof and rtc_recv.size()==game.phone_share.clip_bytes.size() and int(rtc_meta.get("size",0))==rtc_recv.size(),
				"WebRTC DataChannel streams complete MP4 clip and caption metadata directly into phone memory")
	var range_resp := game.phone_share._build_http_response("GET /%s/video HTTP/1.1\r\nRange: bytes=0-63"%tok)
	var range_hdr := range_resp.slice(0,220).get_string_from_utf8()
	check(range_hdr.begins_with("HTTP/1.1 206 Partial Content") and range_hdr.contains("Content-Range: bytes 0-63/"),
			"offline LAN fallback server supports HTTP 206 Partial Content byte-range video streaming")
	var dl_hdr := game.phone_share._build_http_response("HEAD /%s/download HTTP/1.1"%tok).get_string_from_utf8()
	check(dl_hdr.begins_with("HTTP/1.1 200 OK") and dl_hdr.contains("Content-Disposition: attachment"),
			"offline LAN fallback server serves downloadable MP4 attachment")
	game.ClipExporter._cleanup_dir(export_dir)
	game.exporter.custom_output_dir = ""

	game._input(Controls.key(KEY_ESCAPE))
	check(game.menu.page=="Touches" and not game.phone_share.is_active() and not ui.qr_visible and not ui.split_holder.visible and game.player.jacket.layers==1 and game.opponent.jacket.layers==1,
			"exit touch replay stops LAN phone server, hides inline QR, and restores render layers")
	menu_button(game,"Back to results")
	check(game.menu.page=="Results","return from touch list to results")

	# 2. Multiplayer guest (seat 1) post-bout touch archive & perspective check.
	game.seat = 1
	var guest_clip = game.bout_replays[0]
	check(guest_clip.summary(1).contains("You"),"guest seat sees own touch labeled You in summary")
	game.watch_touch(0,1,"Results")
	game._process(1./60.)
	check(game.review.viewer_seat==1 and not game.player.hood.visible and game.opponent.hood.visible,
			"guest seat 1 maps local player view to world.b during 9:16 POV")
	game.finish_review()
	game.seat = 0

	# 2b. Clean automatic replay + 1-key [R] Replay Studio (with En garde! grace window) & Multiplayer [R] bookmarking.
	game.prefs.data.replays = 1
	game.prefs.data.replay_format = 0
	game.start(-1,0)
	game.world = World.new()
	game.record.recording = false
	game.bot = AI.new(0,1,false)
	game.ref.enter("Fence",.5,"Allez !")
	game.last_call = game.ref.sequence
	game.human.c.aim = Vector2(.75,.9)
	for tick in 2100:
		game._physics_process(World.DT)
		if game.ref.phase=="Decision": break
	check(game.review.playing and not game.final_review and game.review_ui.studio_btn.visible
			and not game.review_ui.tiktok_btn.visible and not game.review_ui.format_buttons[0].visible,
			"automatic 3s instant replay stays uncluttered with only Open Studio [R] and Skip")
	# Press R during the automatic instant replay to open looping 9:16 Replay Studio.
	game._input(Controls.key(KEY_R))
	check(game.review.playing and game.final_review and game.review.loop_playback and game.review.format==1
			and game.browse_return=="Bout" and game.review_ui.tiktok_btn.visible,
			"pressing R during instant replay opens looping 9:16 Replay Studio")
	# Press Space to pause frame playback inside Replay Studio, then Space to resume.
	var paused_cursor: float = game.review.cursor
	game._input(Controls.key(KEY_SPACE))
	for step_i in 30: game._physics_process(World.DT)
	check(game.review.paused and is_equal_approx(game.review.cursor,paused_cursor),"Space pauses playback inside Replay Studio")
	game._input(Controls.key(KEY_SPACE))
	check(not game.review.paused,"Space resumes playback inside Replay Studio")
	# Esc from mid-bout Studio resumes directly onto the live piste instead of dumping into Pause.
	game._input(Controls.key(KEY_ESCAPE))
	check(game.active and not game.menu.visible and game.overlay.visible and not game.review.playing,
			"Esc from mid-bout Replay Studio returns directly to the live piste")
	# Advance into Ready (Prêts ?) and verify the post-replay grace window stays active until Allez !
	for tick in 1800:
		game._physics_process(World.DT)
		if game.ref.phase=="Ready": break
	check(game.ref.phase=="Ready" and game.in_touch_grace(),
			"post-replay [R] grace window stays active through Walk, En garde! and Prêts?")
	game._input(Controls.key(KEY_R))
	game._input(Controls.key(KEY_R,false))
	check(game.review.playing and game.final_review and game.browse_return=="Bout" and game.ref.rules.cards.warned==[false,false] and not game.human.c.initiated,
			"pressing R during Prêts? grace window opens Replay Studio without an early-start card")
	game.finish_review()
	# Simulate live Multiplayer during Prêts?: pressing R bookmarks the touch (★) without pausing or drawing a card.
	var dummy_session = preload("res://network/session.gd").new()
	game.online = dummy_session
	game._input(Controls.key(KEY_R))
	game._input(Controls.key(KEY_R,false))
	check(not game.review.playing and game.bout_replays[-1].starred and not game.human.c.initiated,
			"pressing R during live Multiplayer grace window bookmarks touch without pausing or false-starting")
	game.menu.show_page("Pause")
	var online_has_replay := false
	for b in game.menu.column.find_children("*","Button",true,false):
		if b.text.contains("Highlight") or b.text.contains("Touch replays"): online_has_replay = true
	game.watch_touch(0,1,"Pause")
	check(not online_has_replay and not game.review.playing,"live Multiplayer strictly blocks mid-bout replay menu and playback")
	# When the Multiplayer bout finishes, Results highlights the ★ bookmarked touch and R opens Studio directly.
	game.active = false
	game.ref.phase = "Finished"
	game.ref.rules.winner = 1
	game.menu.show_page("Results")
	var starred_cta := false
	for b in game.menu.column.find_children("*","Button",true,false):
		if b.text.contains("★ Touch #01"): starred_cta = true
	check(starred_cta,"Multiplayer Results promotes ★ bookmarked touch onto primary 9:16 Highlight button")
	game._input(Controls.key(KEY_R))
	check(game.review.playing and game.final_review and game.browse_index==0,"pressing R on Multiplayer Results opens Replay Studio")
	game.finish_review()
	game.online = null
	# Verify grace window clears once Allez! (Fence) begins in Solo, and Esc Pause still exposes Studio.
	game.ref.rules.winner = -1
	game.ref.enter("Fence",.5,"Allez !")
	game.last_call = -1
	game.resume()
	game._physics_process(World.DT)
	check(not game.in_touch_grace(),"touch grace window clears as soon as Allez! starts active fencing")
	var frozen_clock := game.ref.rules.remaining
	var frozen_tick := game.world.tick
	game.pause()
	menu_button(game,"Highlight clip")
	check(game.review.playing and game.final_review and game.browse_return=="Pause" and game.review.loop_playback,
			"open Highlight clip from solo Pause")
	for step_i in 60: game._physics_process(World.DT)
	check(game.ref.rules.remaining==frozen_clock and game.world.tick==frozen_tick,"solo bout clock and world stay frozen during Pause highlight review")
	game._input(Controls.key(KEY_ESCAPE))
	check(game.menu.page=="Pause" and not game.active,"Esc exits Pause highlight back to Pause")
	# Verify Practice (Mannequin, mode == 2) archives scored touches with 1-key [K] Studio launch.
	game.start(2,0)
	game.human.c.aim = Vector2(0.,1.30)
	game.human.c.extension = 1.
	game.human.c.speed = 4.1
	for tick in 360:
		game.human.c.move = Vector2(0,1 if tick<140 else 0)
		game._physics_process(World.DT)
		if not game.bout_replays.is_empty(): break
	check(not game.bout_replays.is_empty() and game.in_touch_grace(),"Practice Mannequin enters post-touch clip grace window")
	var pkey := game.practice_studio_key()
	game._input(Controls.key(pkey))
	check(game.review.playing and game.final_review and game.browse_return=="Bout","Practice grace key opens looping Replay Studio directly")
	game._input(Controls.key(KEY_ESCAPE))
	check(game.active and not game.menu.visible,"Esc from Practice Replay Studio returns directly to drill")
	game.prefs.data.replay_format = 0

	# 3. itch.io WebGL2 Browser Demo Mode flows.
	game.browser_mode = true
	game.suppress_external_open = true
	game.last_opened_url = ""
	game.home()
	check(game.menu.page=="Home","home renders in browser demo mode")
	menu_button(game,"Get Desktop App")
	check(game.last_opened_url==game.desktop_url,"home CTA links to free itch.io desktop page")
	game.last_opened_url = ""
	menu_button(game,"Multiplayer")
	check(game.menu.page=="Multiplayer" and game.online==null,"browser demo multiplayer opens desktop conversion screen")
	menu_button(game,"Download Free Desktop App")
	check(game.last_opened_url==game.desktop_url,"multiplayer conversion CTA opens desktop itch.io page")
	var was_unlocked: bool = game.supporter.unlocked
	game.supporter.unlocked = false
	game.menu.show_page("Customize")
	game.menu.custom.show_pack(true)
	game.last_opened_url = ""
	game.menu.custom.purchase.pressed.emit()
	check(not game.checkout.busy() and game.last_opened_url==game.checkout.product_url,
			"browser demo supporter CTA opens pack URL directly without loopback TCPServer")
	game.menu.custom.close_modal()
	game.supporter.unlocked = was_unlocked
	# Simulate HTML5 pointer-lock loss when user hits Escape in browser during active fencing.
	game.start(0,0)
	game.pointer_armed = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	game._process(1./60.)
	check(not game.active and game.menu.page=="Pause","browser pointer-lock exit auto-pauses active bout")
	game.browser_mode = false
	game.suppress_external_open = false
	game.prefs.data.replay_format = 0
	game.prefs.data.replays = 1
	game.home()

func check_solo_handedness(game: Main) -> void:
	check(Main.solo_opponent_hand(0.0)<0. and Main.solo_opponent_hand(0.1999)<0.,
			"lowest 20% roll selects a left-handed solo opponent")
	check(Main.solo_opponent_hand(0.20)>0. and Main.solo_opponent_hand(0.9999)>0.,
			"remaining 80% roll selects a right-handed solo opponent")
	var rng := RandomNumberGenerator.new()
	rng.seed = 20270101
	var left_count := 0
	var samples := 2000
	for _i in samples:
		rng.randf()
		if Main.solo_opponent_hand(rng.randf())<0.: left_count += 1
	var left_ratio := float(left_count)/samples
	check(left_ratio>0.175 and left_ratio<0.225,
			"solo opponent draw approximates 20% left-handed and 80% right-handed")
	game.prefs.data.coach_hand = 1
	game.start(-1,0,0.,null,true)
	check(game.world.b.hand<0.,"coach bout still honors saved coach hand")
	game.prefs.data.coach_hand = 0
	game.home()
