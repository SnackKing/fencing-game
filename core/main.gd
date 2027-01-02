extends Node3D
const World = preload("res://simulation/world.gd")
const Tutorial = preload("res://practice/tutorial.gd")
const Human = preload("res://input/human.gd")
const AI = preload("res://ai/opponent.gd")
const Referee = preload("res://referee/director.gd")
const View = preload("res://rendering/athlete_view.gd")
const Menu = preload("res://ui/menu.gd")
const Command = preload("res://controllers/command.gd")
const G = preload("res://rendering/geometry.gd")
const Record = preload("res://replay/recorder.gd")
const Session = preload("res://network/session.gd")
const SOLO_LEFT_HAND_CHANCE := 0.20

static func solo_opponent_hand(roll: float) -> float:
	return -1.0 if roll<SOLO_LEFT_HAND_CHANCE else 1.0
var online: Session
var seat := 0
var network_revision := -1
var supporter := preload("res://core/supporter.gd").new()
var checkout := preload("res://core/itch_checkout.gd").new()
var prefs := preload("res://core/preferences.gd").new()
var career := preload("res://core/career.gd").new()
var arena := preload("res://rendering/arena.gd").new()
var sound := preload("res://audio/mixer.gd").new()
var overlay := preload("res://ui/overlay.gd").new()
var camera := Camera3D.new()
const TouchReplay = preload("res://replay/touch_replay.gd")
const ClipExporter = preload("res://replay/clip_exporter.gd")
const PhoneShare = preload("res://replay/phone_share.gd")
var exporter := ClipExporter.new()
var phone_share := PhoneShare.new()
var _phone_render_queued := false
var final_review := false
var review := TouchReplay.new()
var bout_capture := TouchReplay.new()
var bout_replays: Array = []
var browse_index := -1
var browse_return := "Results"
var touch_grace := false
var practice_grace := 0.0
var practice_hit_wait := -1
var practice_hit_mask := [false,false]
var review_ui := preload("res://ui/replay_view.gd").new()
var live_camera := Transform3D.IDENTITY
var menu: Menu
var player: View
var opponent: View
var world: World
var human := Human.new()
var tutorial: Tutorial
var ref: Referee
var bot: AI
var target := Node3D.new()
var record: Record
var level := 0
var mode := -1
var practice_lights := [false,false]
var cost := 0.0
var seed_value := 0
var last_call := -1
var showcase := false
var showcase_pose := Command.new()
var active := false
var smooth_y := 1.62
var quality := true
var aim_yaw := 0.0
var aim_pitch := -0.32
var headless := DisplayServer.get_name()=="headless"
var browser_mode := OS.has_feature("web")
var pointer_armed := false
var desktop_url := str(ProjectSettings.get_setting("supporter/game_url","https://snackking.itch.io/double-touch")).strip_edges()
var last_opened_url := ""
var suppress_external_open := false

func open_external(url: String) -> Error:
	var target_url := url.strip_edges()
	if target_url.is_empty(): return ERR_INVALID_PARAMETER
	if Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	pointer_armed = false
	last_opened_url = target_url
	if suppress_external_open or headless: return OK
	return OS.shell_open(target_url)

func _ready() -> void:
	get_tree().auto_accept_quit = false
	prefs.read()
	career.read(prefs.file.get_basename()+".career.cfg")
	supporter.restore(checkout.product_id)
	add_child(checkout)
	checkout.verified.connect(_pack_verified)
	Input.use_accumulated_input = false
	add_child(arena)
	add_child(sound)
	add_child(phone_share)
	camera.near = 0.023
	add_child(camera)
	player = View.new(true)
	opponent = View.new()
	add_child(player)
	add_child(opponent)
	add_child(target)
	for i in 6:
		var r := 0.175-i*0.031
		var disc := G.rod(target,r,r,G.material(["142038","f1f5fa","263e58","f1f5fa","de483a","ffb74d"][i],0.12),64)
		G.align_part(disc,Vector3.FORWARD*0.02,Vector3.BACK*i*0.0002)
	G.box(target,Vector3(0,-0.832,-0.05),Vector3(0.043,1.64,0.05),arena.navy)
	var layer := CanvasLayer.new()
	add_child(layer)
	overlay.app = self
	layer.add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(review_ui)
	review_ui.skip.pressed.connect(finish_review)
	review_ui.format_changed.connect(set_replay_format)
	review_ui.touch_stepped.connect(step_touch_replay)
	review_ui.restart_requested.connect(restart_replay)
	review_ui.export_requested.connect(export_social_clip)
	review_ui.studio_requested.connect(open_replay_studio.bind("Bout"))
	review_ui.scrubbed.connect(render_review_frame)
	review_ui.pov_changed.connect(_sync_phone_share_session)
	review_ui.qr_ip_cycled.connect(_cycle_phone_share_ip)
	phone_share.clip_requested.connect(_on_phone_clip_requested)
	phone_share.url_changed.connect(_sync_phone_share_session)
	menu = Menu.new(self)
	add_child(menu)
	configure()
	home()

func configure() -> void:
	var p := prefs.data
	human.keys = prefs.keys
	human.auto_roll = bool(p.auto_roll)
	human.weapon_hand = (world.a.hand if seat==0 else world.b.hand) if world else 1.
	human.sensitivity = p.sensitivity
	human.sweep_sensitivity = p.sweep_sensitivity
	human.auto_center = bool(p.auto_center)
	human.link_hand = bool(p.link_hand)
	human.sweep_speed = p.sweep_speed
	human.reverse_wheel = bool(p.reverse_wheel)
	human.stride = p.stride
	human.depth = p.depth
	sound.volume = p.volume
	AudioServer.set_bus_volume_db(0,linear_to_db(p.volume))
	quality = bool(p.quality)
	arena.lights[0].shadow_enabled = quality
	get_viewport().msaa_3d = Viewport.MSAA_4X if quality else Viewport.MSAA_DISABLED
	if not headless:
		var window := get_window()
		if browser_mode:
			var web_display := Window.MODE_FULLSCREEN if p.display>=1 else Window.MODE_WINDOWED
			if window.mode!=web_display: window.mode = web_display
		else:
			var requested: Vector2i = [Vector2i(1280,720),Vector2i(1600,900),Vector2i(1920,1080)][p.resolution]
			var display := Window.MODE_FULLSCREEN if p.display==2 else Window.MODE_WINDOWED
			if window.mode!=display: window.mode = display
			if p.display!=2: window.borderless = p.display==1
			if p.display!=2 and window.size!=requested: window.size = requested
	if menu and tutorial:
		overlay.coach_keys = overlay.TutorialView.bindings(menu,prefs.keys)
		if tutorial.parry or tutorial.title in ["Flick","Forearm rotation"]: human.auto_center = false
	if not p.replays: finish_review()
	if not showcase and not review.playing: camera.fov = p.fov

func _pack_verified(product_id: int) -> void:
	supporter.confirm(product_id)
	# Leaving the fitting room during checkout must not interrupt a live bout.
	if showcase: opponent.dress(supporter.equipped)

func home() -> void:
	if online: online.close()
	online = null
	seat = 0
	tutorial = null
	active = false
	touch_grace = false
	practice_grace = 0.0
	finish_review()
	showcase = true
	overlay.visible = false
	player.visible = false
	opponent.visible = true
	target.visible = false
	ref = null
	preview_fencer()
	menu.show_page("Home" if prefs.introduced else "Welcome")

func preview_fencer() -> void:
	world = World.new(-1,1.,false,1. if prefs.data.hand==0 else -1.,prefs.data.grip==1)
	arena.set_training(false)
	opponent.set_coach(false)
	opponent.dress(supporter.equipped)
	set_score_lights(false,false)
	showcase_pose.aim = Vector2(0.05,1.62)
	showcase_pose.extension = 0.42
	showcase_pose.lean = .12
	for i in 130: world.b.step(showcase_pose,World.DT)
	opponent.update(world.b)
	camera.position = world.b.center+Vector3(.14+.20*world.b.hand,1.22,2.78)
	camera.fov = 43
	camera.look_at(world.b.center+Vector3(-0.62,0.90,0))

func multiplayer_menu(message := "") -> void:
	home()
	menu.network_error = message
	menu.show_page("Multiplayer")

func connect_lobby(create: bool,value: String,dedicated := false,via_internet := false) -> void:
	if online: return
	online = Session.new()
	online.career = career
	online.rated = create and menu.lobby_view.rated
	online.local_outfit = supporter.equipped.duplicate()
	network_revision = -1
	var kit := int(prefs.data.hand)+2*int(prefs.data.grip)
	if create and via_internet: online.start_internet(kit)
	elif create: online.host(value,kit,dedicated)
	else: online.join(value,kit)
	menu.show_page("Lobby")

func begin_online() -> void:
	finish_review()
	review = TouchReplay.new()
	bout_replays.clear()
	bout_capture.reset()
	browse_index = -1
	touch_grace = false
	practice_grace = 0.0
	practice_hit_wait = -1
	practice_hit_mask = [false,false]
	seat = online.seat
	player.dress(supporter.equipped)
	opponent.set_coach(false)
	opponent.dress(online.outfits[1-seat])
	world = online.world
	ref = online.ref
	mode = -1
	bot = null
	tutorial = null
	human = Human.new()
	last_call = -1
	showcase = false
	configure()
	sound.contact.reset()
	player.visible = true
	opponent.visible = true
	target.visible = false
	aim_yaw = PI*seat
	aim_pitch = -.32
	smooth_y = world.a.joints.head.y+.027
	if headless or get_window().has_focus(): resume()
	else: pause()

func network_tick() -> void:
	online.tick()
	if network_revision!=online.revision:
		network_revision = online.revision
		match online.state:
			"Connecting","Lobby": menu.show_page("Lobby")
			"Error":
				multiplayer_menu(online.error)
				return
			"Playing": begin_online()
			"Finished":
				_archive_bout_touch(true)
				touch_grace = false
				active = false
				overlay.hide()
				menu.show_page("Results")
	if online.state!="Playing": return
	if last_call!=ref.sequence:
		last_call = ref.sequence
		human.begin_exchange()
		if ref.phase!="Fence": _archive_bout_touch(true)
		if ref.phase=="Fence":
			touch_grace = false
			bout_capture.reset()
		sound.call_ref(ref.subtitle)
	var me := world.a if seat==0 else world.b
	var c := human.sample(world.tick,me.w.extension) if active else Command.new()
	online.send_input(c)
	c.initiated = false
	c.lunge = false
	c.fleche = false
	var net_impact = null
	if online.events:
		if online.events>>8 and world:
			net_impact = sound.Contact.decode(online.events>>8,world.a.w.guard.lerp(world.b.w.guard,.5))
		if active: sound.network_events(world,online.events)
		online.events = 0
	if ref and ref.phase=="Fence" and world:
		bout_capture.capture(world,ref.rules.lights,ref.rules.score,net_impact,true)

func start(drill: int,rating: int,practice_hand := 0.,lesson: Tutorial = null,short_bout := false) -> void:
	tutorial = lesson
	finish_review()
	review = TouchReplay.new()
	bout_replays.clear()
	bout_capture.reset()
	browse_index = -1
	touch_grace = false
	practice_grace = 0.0
	practice_hit_wait = -1
	practice_hit_mask = [false,false]
	set_score_lights(false,false)
	sound.contact.reset()
	level = rating
	mode = drill
	seed_value = randi()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var enemy_grip := rng.randf()>0.5
	var enemy_hand := solo_opponent_hand(rng.randf())
	if mode>=0 or short_bout:
		enemy_hand = 1. if prefs.data.coach_hand==0 else -1.
		if practice_hand!=0.: enemy_hand = practice_hand
		if mode!=World.Drills.SPARRING: enemy_grip = false
	world = World.new(mode,1.0 if prefs.data.hand==0 else -1.0,prefs.data.grip==1,enemy_hand,enemy_grip)
	bot = AI.new(level,seed_value+7,enemy_grip)
	arena.set_training(mode>=0 or short_bout)
	opponent.set_coach(mode>=0 or short_bout)
	player.dress(supporter.equipped)
	opponent.dress(supporter.Kit.EMPTY)
	ref = Referee.new(seed_value) if mode<0 else null
	if short_bout: ref.rules.goal = 5
	record = Record.new()
	human = Human.new()
	showcase = false
	last_call = -1
	configure()
	if tutorial:
		tutorial.setup(world,human)
		overlay.coach_keys = overlay.TutorialView.bindings(menu,prefs.keys)
		smooth_y = world.a.joints.head.y+.027
	overlay.trail.clear()
	player.visible = true
	opponent.visible = mode<0 or mode>=2
	target.visible = not opponent.visible
	aim_yaw = 0
	aim_pitch = -0.32
	resume()

func resume_course(hard: bool) -> void:
	var size := Tutorial.ADVANCED.size() if hard else Tutorial.BASIC.size()
	var i := int(hard)
	if prefs.cursor[i]>=size:
		start_tutorial(hard,size-1)
		open_lesson(size)
	else: start_tutorial(hard,prefs.cursor[i])

func start_tutorial(advanced: bool,index := 0,passed := {},coach := 0.) -> void:
	var i := int(advanced)
	prefs.current_course = i
	if not passed.is_empty(): prefs.passed[i] = passed
	prefs.cursor[i] = index
	prefs.save()
	var lesson := Tutorial.new(advanced,index,prefs.passed[i])
	start(lesson.mode,0,coach,lesson)

func open_lesson(index: int) -> void:
	if index<0: return
	var course := int(tutorial.advanced)
	if index>tutorial.index and not tutorial.passed.has(tutorial.index):
		prefs.skipped[course][tutorial.index] = true
	if index>=tutorial.lessons.size():
		prefs.cursor[course] = tutorial.lessons.size()
		prefs.save()
		active = false
		human.clear_keys()
		overlay.hide()
		menu.show_page("Summary")
		return
	start_tutorial(tutorial.advanced,index,tutorial.passed,world.b.hand)

func restart() -> void:
	if tutorial: open_lesson(tutorial.index)
	else: start(mode,level,world.b.hand,null,ref!=null and ref.rules.goal==5)

func switch_opponent_hand() -> void:
	if mode<2 or showcase: return
	if tutorial:
		start_tutorial(tutorial.advanced,tutorial.index,tutorial.passed,-world.b.hand)
		return
	if mode==World.Drills.SPARRING:
		start(mode,level,-world.b.hand)
		return
	reset_partner(-world.b.hand)

func reset_partner(hand: float) -> void:
	# Start a fresh repetition without changing the player's kit, the
	# opponent's appearance or either practice score.
	var previous := world
	world = World.new(mode,world.a.hand,world.a.w.french,hand,world.b.w.french)
	world.drills.hits = previous.drills.hits
	if mode==World.Drills.SPARRING:
		world.a.load_state.value = previous.a.load_state.value
		world.b.load_state.value = previous.b.load_state.value
	human.begin_exchange()
	bot.begin_exchange()
	bout_capture.reset()
	practice_hit_wait = -1
	practice_hit_mask = [false,false]
	practice_lights = [false,false]
	overlay.trail.clear()
	sound.contact.reset()
	set_score_lights(false,false)
	aim_yaw = 0.
	aim_pitch = -.32
	smooth_y = world.a.joints.head.y+.027
	if not active: resume()

func resume() -> void:
	menu.visible = false
	active = true
	overlay.visible = not review.playing
	if review.playing:
		if final_review: _sync_phone_share_session()
		else: review_ui.clear_inline_qr()
		var clip_score: Array = review.score_after if final_review else (ref.rules.score if ref else world.drills.hits)
		review_ui.present(review,camera,clip_score,menu.key_name(prefs.keys.skip),seat,final_review,browse_index,bout_replays.size(),browse_return)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if review.playing else Input.MOUSE_MODE_CAPTURED
	pointer_armed = browser_mode and not review.playing and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED
func pause() -> void:
	if exporter.exporting: return
	pointer_armed = false
	if final_review:
		finish_review()
		return
	active = false
	review_ui.hide()
	# Keep practice panels from showing through the pause menu.
	if tutorial or mode>=0: overlay.hide()
	human.clear_keys()
	if human.auto_center: human.center_hand()
	menu.show_page("Pause")
func _notification(what: int) -> void:
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT and active and not final_review: pause()
	if what==NOTIFICATION_WM_CLOSE_REQUEST: shutdown()

func shutdown() -> void:
	active = false
	phone_share.stop()
	if online: online.close()
	sound.shutdown()
	# Give the mixer thread time to release the last playback references.
	await get_tree().create_timer(0.18).timeout
	get_tree().quit()

func _input(e: InputEvent) -> void:
	if not menu or exporter.exporting: return
	if menu.visible and menu.waiting:
		menu.capture(e)
		get_viewport().set_input_as_handled()
		return
	if e.is_action_pressed("ui_cancel"):
		if final_review: finish_review()
		elif active: pause()
		elif menu.page=="Pause": resume()
		elif menu.page in ["Profile","Welcome"]: menu.welcome.cancel(menu)
		elif menu.page=="Customize": menu.custom.cancel()
		elif menu.page in ["Lobby","Join"]: multiplayer_menu()
		elif menu.page=="Career": menu.show_page("Multiplayer")
		elif menu.page=="Touches": menu.show_page(menu.touches_origin)
		elif menu.page=="Lessons": menu.show_page("Pause")
		elif menu.page in ["Swap","Defaults"]: menu.show_page("Controls")
		elif menu.page in ["Settings","Controls"]: menu.done()
		elif menu.page!="Home": home()
		get_viewport().set_input_as_handled()
		return
	if not active:
		if menu.visible and menu.page=="Results" and e is InputEventKey and e.pressed and not e.echo and e.keycode==KEY_R and not bout_replays.is_empty():
			open_replay_studio("Results")
			get_viewport().set_input_as_handled()
		return
	if review.playing:
		if e.is_pressed() and not e.is_echo():
			var code := Human.wheel_code(Human.code(e),human.reverse_wheel)
			if code==prefs.keys.skip:
				finish_review()
				get_viewport().set_input_as_handled()
			elif not final_review and code==KEY_R:
				open_replay_studio("Bout")
				get_viewport().set_input_as_handled()
			elif final_review and code==KEY_SPACE:
				review.paused = not review.paused
				review_ui._layout_controls()
				review_ui.queue_redraw()
				get_viewport().set_input_as_handled()
			elif final_review and code in [KEY_1,KEY_2,KEY_3]:
				set_replay_format(code-KEY_1)
				get_viewport().set_input_as_handled()
			elif final_review and code in [KEY_LEFT,KEY_RIGHT]:
				step_touch_replay(-1 if code==KEY_LEFT else 1)
				get_viewport().set_input_as_handled()
			elif final_review and code==KEY_R:
				restart_replay()
				get_viewport().set_input_as_handled()
			elif final_review and code==KEY_B:
				review.starred = not review.starred
				review_ui._layout_controls()
				review_ui.queue_redraw()
				get_viewport().set_input_as_handled()
			elif final_review and code==KEY_L:
				review.loop_playback = not review.loop_playback
				resume()
				get_viewport().set_input_as_handled()
		return
	if not tutorial and in_touch_grace() and e is InputEventKey:
		var trigger := KEY_R if ref else practice_studio_key()
		if trigger!=0 and e.keycode==trigger:
			if e.pressed and not e.echo:
				if online: toggle_bookmark_latest()
				else: open_replay_studio("Bout")
			get_viewport().set_input_as_handled()
			return
	if tutorial:
		if e.is_pressed() and not e.is_echo():
			var key := Human.wheel_code(Human.code(e),human.reverse_wheel)
			# Never steal a custom movement or weapon binding for navigation.
			if key==prefs.keys.reset:
				restart()
				return
			if key==prefs.keys.switch_hand:
				switch_opponent_hand()
				return
			if key in [KEY_LEFT,KEY_RIGHT] and not prefs.keys.values().has(key):
				open_lesson(tutorial.index+(1 if key==KEY_RIGHT else -1))
				return
		if not tutorial.done and not tutorial.failure: tutorial.input(human.event(e))
		return
	var action := human.event(e)
	if action=="skip" and ref and ref.phase=="Break":
		if online: online.skip_break()
		else: ref.skip = true
	if mode>=0:
		if action=="reset": restart()
		elif action=="switch_hand": switch_opponent_hand()
		elif action=="diagnostics": overlay.diagnostics = not overlay.diagnostics

func _archive_bout_touch(allow_inferred := false) -> void:
	if not ref or not world or bout_capture.first_tick<0: return
	if (ref.rules.lights[0] or ref.rules.lights[1]) and bout_capture.finalize_window(world.tick,ref.rules.lights,ref.rules.score,world if allow_inferred else null):
		if bout_capture.awarded:
			bout_replays.append(bout_capture.clone_clip(bout_replays.size()+1,ref.rules.score))
			touch_grace = true
	bout_capture.reset()

func _archive_practice_touch() -> void:
	if not world or not world.drills or bout_capture.first_tick<0: return
	if (practice_hit_mask[0] or practice_hit_mask[1]) and bout_capture.finalize_window(world.tick,practice_hit_mask,world.drills.hits,world):
		bout_capture.awarded = true
		var next_num: int = (int(bout_replays[-1].touch_number)+1) if not bout_replays.is_empty() else 1
		bout_replays.append(bout_capture.clone_clip(next_num,world.drills.hits))
		if bout_replays.size()>20: bout_replays.pop_front()
		practice_grace = 5.0
	bout_capture.reset()
	practice_hit_wait = -1
	practice_hit_mask = [false,false]

func in_touch_grace() -> bool:
	if bout_replays.is_empty(): return false
	if ref: return touch_grace and ref.phase not in ["Fence","Finished","Salute"]
	return mode>=2 and not tutorial and practice_grace>0.

func practice_studio_key() -> int:
	if not prefs.keys.values().has(KEY_R): return KEY_R
	if not prefs.keys.values().has(KEY_K): return KEY_K
	return 0

func preferred_highlight_index() -> int:
	if bout_replays.is_empty(): return -1
	for i in range(bout_replays.size()-1,-1,-1):
		if bout_replays[i].starred: return i
	return bout_replays.size()-1

func studio_default_format() -> int:
	var saved := int(prefs.data.replay_format)
	return saved if saved!=TouchReplay.Format.WIDE else TouchReplay.Format.VERTICAL_CUT

func toggle_bookmark_latest() -> void:
	if bout_replays.is_empty(): return
	var latest = bout_replays[-1]
	latest.starred = not latest.starred
	overlay.queue_redraw()

func open_replay_studio(origin := "Bout",index := -1) -> void:
	if online and (not ref or ref.phase!="Finished"): return
	var target_idx := preferred_highlight_index() if index<0 else index
	if origin in ["Bout","Pause"] and index<0 and not bout_replays.is_empty():
		target_idx = bout_replays.size()-1
	if target_idx>=0 and target_idx<bout_replays.size():
		watch_touch(target_idx,studio_default_format(),origin,true)
	elif not online and review.playing and not final_review:
		browse_index = -1
		browse_return = origin
		final_review = true
		review.loop_playback = true
		review.paused = false
		review.restart_playback(studio_default_format())
		_sync_review_visibility()
		resume()

func watch_final() -> void:
	if not ref or ref.phase!="Finished": return
	if not bout_replays.is_empty():
		watch_touch(bout_replays.size()-1,int(prefs.data.replay_format),"Results",false)
		return
	if online or review.last_tick<0: return
	browse_index = -1
	browse_return = "Results"
	review.loop_playback = false
	begin_review(int(prefs.data.replay_format))
	final_review = review.playing

func watch_touch(index: int,mode_format := -1,origin := "Results",loop_clip := true) -> void:
	if index<0 or index>=bout_replays.size(): return
	# Never allow mid-bout replay inspection during a live multiplayer match.
	if online and (not ref or ref.phase!="Finished"): return
	var chosen := int(prefs.data.replay_format) if mode_format<0 else mode_format
	if not review.playing: live_camera = camera.transform
	elif not final_review: review.playing = false
	browse_index = index
	browse_return = origin
	review = bout_replays[index]
	review.viewer_seat = seat
	review.pov_side = review.default_pov_side(seat)
	review.loop_playback = loop_clip
	review.restart_playback(chosen)
	final_review = true
	_enter_review_stage()

func step_touch_replay(delta: int) -> void:
	if not final_review or bout_replays.size()<=1: return
	var next_idx := clampi(browse_index+delta,0,bout_replays.size()-1)
	if next_idx==browse_index: return
	watch_touch(next_idx,review.format,browse_return,review.loop_playback)

func restart_replay() -> void:
	if not review.playing: return
	if not final_review and not online: review.loop_playback = true
	review.restart_playback()
	sound.play_impact(review.current_impact())
	resume()

func set_replay_format(new_format: int) -> void:
	new_format = clampi(new_format,0,2)
	prefs.data.replay_format = new_format
	if not review.playing: return
	# Hold solo mid-bout replays open when the player actively switches into 9:16.
	if not final_review and not online and new_format!=TouchReplay.Format.WIDE:
		review.loop_playback = true
	review.pov_side = review.default_pov_side(seat)
	review.restart_playback(new_format)
	_sync_review_visibility()
	resume()

func _enter_review_stage() -> void:
	_sync_review_visibility()
	arena.set_review(true)
	sound.play_impact(review.current_impact())
	human.begin_exchange()
	resume()

func _sync_review_visibility() -> void:
	if review.format==TouchReplay.Format.VERTICAL_SPLIT:
		player.set_first_person(false)
		opponent.set_first_person(false)
		player.set_head_layer(2)
		opponent.set_head_layer(4)
		review_ui.attach_world(get_world_3d(),get_viewport().msaa_3d)
	elif review.in_first_person():
		player.set_head_layer(1)
		opponent.set_head_layer(1)
		player.set_first_person(review.pov_side==seat)
		opponent.set_first_person(review.pov_side!=seat)
	else:
		player.set_head_layer(1)
		opponent.set_head_layer(1)
		player.set_first_person(false)
		opponent.set_first_person(false)

func begin_review(mode_format := -1) -> void:
	var chosen := int(prefs.data.replay_format) if mode_format<0 else mode_format
	if not prefs.data.replays or not review.begin(world,ref.rules.lights,ref.rules.score,chosen,seat): return
	review.loop_playback = false
	live_camera = camera.transform
	_enter_review_stage()

func export_social_clip(target: int,force_mov := false) -> String:
	if exporter.exporting or not review.playing: return ""
	review_ui.set_export_busy(true,target)
	var out := await exporter.export_and_share(self,target,force_mov)
	if final_review and review.playing:
		_sync_phone_share_session()
		if _phone_render_queued and not phone_share.has_ready_clip():
			_phone_render_queued = false
			return await export_social_clip(ClipExporter.Target.PHONE_QR,false)
	_phone_render_queued = false
	return out

func _sync_phone_share_session() -> void:
	if OS.has_feature("web") or not final_review or not review.playing:
		review_ui.clear_inline_qr()
		return
	var url := phone_share.ensure_session()
	if url.is_empty():
		review_ui.clear_inline_qr()
		return
	var is_vertical := review.format!=TouchReplay.Format.WIDE
	var caption := exporter.build_share_caption(review,seat,ClipExporter.Target.PHONE_QR,is_vertical)
	var cached := exporter.get_cached_clip(review,review.format,false)
	if not cached.is_empty():
		phone_share.set_ready_clip(cached,caption)
	elif not exporter.exporting:
		phone_share.set_pending_clip(caption)
	review_ui.set_inline_qr(url,phone_share.available_ips(),phone_share.active_ip)

func _on_phone_clip_requested() -> void:
	if not final_review or not review.playing: return
	if exporter.exporting:
		_phone_render_queued = true
		return
	_phone_render_queued = false
	export_social_clip(ClipExporter.Target.PHONE_QR,false)

func _cycle_phone_share_ip() -> void:
	if not phone_share.is_session_open(): return
	var ips := phone_share.available_ips()
	if ips.size()<=1: return
	var idx := (ips.find(phone_share.active_ip)+1)%ips.size()
	var url := phone_share.select_ip(ips[idx])
	review_ui.set_inline_qr(url,ips,phone_share.active_ip)

func finish_review() -> void:
	if exporter.exporting: return
	_phone_render_queued = false
	phone_share.stop()
	review_ui.clear_inline_qr()
	var was_playing := review.playing
	var return_to_score := final_review and active
	var target_page := browse_return
	final_review = false
	review.loop_playback = false
	if was_playing and ref and ref.rules.winner>=0 and prefs.data.replays and bout_replays.is_empty():
		review.playing = false
	elif bout_replays.has(review):
		review.playing = false
	else:
		review.reset()
	if not was_playing: return
	review_ui.set_split_active(false)
	review_ui.hide()
	player.set_head_layer(1)
	opponent.set_head_layer(1)
	player.set_first_person(true)
	opponent.set_first_person(false)
	arena.set_review(false)
	camera.transform = live_camera
	camera.fov = prefs.data.fov
	human.begin_exchange()
	if return_to_score:
		var me := world.a if seat==0 else world.b
		var rival := world.b if seat==0 else world.a
		player.update(me)
		opponent.update(rival)
		if ref: set_score_lights(ref.rules.lights[0],ref.rules.lights[1])
		else: set_score_lights(false,false)
		if not ref or ref.phase!="Finished":
			review = TouchReplay.new()
		if target_page=="Bout" and (not ref or ref.phase!="Finished"):
			active = true
			menu.visible = false
			overlay.show()
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			pointer_armed = browser_mode and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED
		else:
			active = false
			overlay.hide()
			var safe_page := target_page if target_page in ["Results","Touches","Pause"] else "Results"
			if safe_page=="Results" and (not ref or ref.phase!="Finished"): safe_page = "Pause"
			menu.show_page(safe_page)
	elif active:
		overlay.show()
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		pointer_armed = browser_mode and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED

func _physics_process(dt: float) -> void:
	if online:
		network_tick()
		if not showcase and not review.playing: return
	if showcase:
		showcase_pose.tick += 1
		var cycle := world.b.balance.cycle
		showcase_pose.lean = .12+.035*sin(cycle)
		showcase_pose.extension = .42+.028*sin(cycle-.7)
		showcase_pose.aim = Vector2(.05+.024*sin(cycle*2.),1.62+.024*cos(cycle))
		world.b.step(showcase_pose,dt)
		return
	if not active or exporter.exporting: return
	if mode>=0 and world.drills.halt_reason and not tutorial:
		if practice_hit_wait>=0: _archive_practice_touch()
		world.finish_drill_motion()
		world.drills.halt_time += dt
		if world.drills.halt_time>=World.Drills.BREAK_TIME:
			reset_partner(world.b.hand)
		return
	if review.playing:
		sound.play_impact(review.advance(dt))
		if review.hold>=review.HOLD_SECONDS: finish_review()
		return
	if tutorial:
		if tutorial.done:
			world.finish_drill_motion()
			tutorial.success_time += dt
			if tutorial.success_time>=Tutorial.SUCCESS_DELAY:
				open_lesson(tutorial.index+1)
			return
		if not tutorial.takes_tick(human):
			if tutorial.failure: world.finish_drill_motion()
			return
	var before := Time.get_ticks_usec()
	var c := human.sample(world.tick,world.a.w.extension)
	var d := Command.new()
	var fencing := ref!=null and ref.phase=="Fence"
	if ref:
		if fencing:
			d = bot.sample(world.tick,world.b,world.a,ref.rules.score[1]-ref.rules.score[0],ref.rules.remaining/1e6)
			ref.wait -= dt
		ref.step(world,c,d)
		record.append(world,ref,c,d)
		if last_call!=ref.sequence:
			last_call = ref.sequence
			if ref.phase=="Halt" or ref.phase=="Fence":
				human.begin_exchange()
				bot.begin_exchange()
			if ref.phase=="Fence":
				touch_grace = false
				review.reset()
				bout_capture.reset()
			if ref.phase=="Halt" or ref.phase=="Decision": _archive_bout_touch(false)
			if ref.phase=="Decision": begin_review()
			sound.call_ref(ref.subtitle)
			if ref.phase=="Finished":
				touch_grace = false
				active = false
				record.finish(world,ref)
				overlay.hide()
				if ref.rules.goal==15:
					prefs.bout_count += 1
					prefs.save()
				menu.show_page("Results")
	else:
		d = tutorial.partner(world) if tutorial else world.drills.step(dt)
		if mode==World.Drills.SPARRING: d = bot.sample(world.tick,world.b,world.a,0,180)
		world.step(c,d)
		if tutorial:
			if world.drills.halt_reason: tutorial.failure = "Too close. Leave space to pass the coach."
			else: tutorial.coach(world,human)
			if tutorial.done:
				var i := int(tutorial.advanced)
				prefs.skipped[i].erase(tutorial.index)
				prefs.cursor[i] = tutorial.index+1
				prefs.save()
		if world.hits[0]>=0 or world.hits[1]>=0: practice_lights = [world.hits[0]>=0,world.hits[1]>=0]
	c.initiated = false
	c.lunge = false
	c.fleche = false
	var impact := sound.update(world,dt,not ref or fencing)
	if fencing:
		bout_capture.capture(world,ref.rules.lights,ref.rules.score,impact)
		if prefs.data.replays:
			review.capture(world,ref.rules.lights,ref.rules.score,impact)
	elif not ref and mode>=2 and not tutorial:
		if practice_grace>0.: practice_grace = maxf(0.,practice_grace-dt)
		var hit_now := [world.hits[0]>=0,world.hits[1]>=0]
		if hit_now[0] or hit_now[1]:
			practice_hit_mask = [practice_hit_mask[0] or hit_now[0],practice_hit_mask[1] or hit_now[1]]
			if practice_hit_wait<0: practice_hit_wait = 11
		bout_capture.capture(world,practice_hit_mask,world.drills.hits,impact)
		if practice_hit_wait>=0:
			practice_hit_wait -= 1
			if practice_hit_wait<=0: _archive_practice_touch()
	cost = lerpf(cost,Time.get_ticks_usec()-before,0.04)

func render_review_frame() -> void:
	review.pose()
	_sync_review_visibility()
	set_score_lights(review.landed(0),review.landed(1))
	player.update(review.a if seat==0 else review.b)
	opponent.update(review.b if seat==0 else review.a)
	var reduced := bool(prefs.data.reduced)
	review.place_camera(camera,reduced,review_ui.stage_height_ratio())
	review_ui.update_split_cameras()
	review_ui.update_offscreen_export(reduced)
	review_ui.queue_redraw()

func _process(dt: float) -> void:
	if showcase:
		opponent.update(world.b)
		return
	if not active: return
	if exporter.exporting:
		render_review_frame()
		return
	if browser_mode and pointer_armed and not review.playing and Input.mouse_mode!=Input.MOUSE_MODE_CAPTURED:
		pause()
		return
	if review.playing:
		render_review_frame()
		return
	var me := world.a if seat==0 else world.b
	var rival := world.b if seat==0 else world.a
	player.update(me)
	if opponent.visible: opponent.update(online.prediction.smoothing.display(rival,dt) if online else rival)
	else: target.position = world.drills.target.center
	var head: Vector3 = me.joints.head+Vector3(0,0.027,-0.026*me.side)
	smooth_y = lerpf(smooth_y,head.y,1-exp(-dt*(8 if prefs.data.reduced else 23)))
	camera.position = Vector3(head.x,smooth_y,head.z)
	var focus: Vector3 = rival.joints.chest if opponent.visible else Vector3(0,1.24,-0.8)
	var delta := focus-camera.position
	var yaw := PI*seat+clampf(atan2(-delta.x*me.side,maxf(0.16,-delta.z*me.side)),-1.08,1.08)
	var pitch := clampf(atan2(delta.y-0.21,maxf(1.3,-delta.z*me.side)),-0.52,-0.325)
	# Level the view as the hips sink. Use only the player's own posture
	# for this correction so it has no effect on aim or weapon motion.
	pitch += minf(.21,me.balance.lunge*me.balance.drop*.60)
	if human.down.has("look"): pitch = -1.14
	aim_yaw = move_toward(aim_yaw,yaw,dt*2.6)
	aim_pitch = move_toward(aim_pitch,pitch,dt*2.0)
	camera.rotation = Vector3(aim_pitch,aim_yaw,0)
	if mode>=0:
		overlay.trail.append(world.a.w.tip())
		if overlay.trail.size()>28: overlay.trail.remove_at(0)
		var recent: bool = world.drills.time-world.drills.last<.33
		set_score_lights(recent and practice_lights[0],recent and practice_lights[1])
	else:
		set_score_lights(ref.rules.lights[0],ref.rules.lights[1])
	overlay.queue_redraw()

# Lights belong to the fencer whose point closed the circuit. A double
# can light both masks even when the rules leave the score unchanged.
func set_score_lights(red: bool,green: bool) -> void:
	if overlay.lights[0]==red and overlay.lights[1]==green: return
	overlay.lights = [red,green]
	var colors := [overlay.RED if red else Color.BLACK,overlay.GREEN if green else Color.BLACK]
	player.hood.signal_color = colors[seat]
	opponent.hood.signal_color = colors[1-seat]
	for i in arena.lamps.size():
		var lit := red if i%2==0 else green
		var m: StandardMaterial3D = arena.lamps[i].material_override
		m.emission_enabled = lit
		if lit:
			m.emission = overlay.RED if i%2==0 else overlay.GREEN
			m.emission_energy_multiplier = 3
