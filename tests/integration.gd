extends SceneTree
const Controls = preload("res://tests/controls.gd")
const Main = preload("res://core/main.gd")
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
	prefs.data.replays = 0
	prefs.data.hand = 1
	prefs.data.auto_center = 1
	prefs.keys.forward = KEY_UP
	prefs.save()
	var recalled := Prefs.new()
	recalled.file = prefs.file
	recalled.read()
	check(recalled.data.hand==1 and recalled.data.auto_center and recalled.keys.forward==KEY_UP,"config roundtrip")
	check(recalled.data.replays==0,"replay opt-out survives relaunch")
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
	root.add_child(game)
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
	game.start(0,0)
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
	# Exercise a short key tap inside a held advance through the real input loop.
	game.human.keys = Human.new().keys
	game._input(Controls.key(KEY_W))
	for i in 20: game._physics_process(World.DT)
	game._input(Controls.key(KEY_G))
	game._input(Controls.key(KEY_G,false))
	for i in 50: game._physics_process(World.DT)
	check(game.world.a.phase=="cross","G during advance reaches flèche crossover")
	game._input(Controls.key(KEY_W,false))
	for i in 200: game._physics_process(World.DT)
	check(game.world.a.phase=="ready" and game.world.a.center.z< -1.1,"flèche run and brake")
	game.start(-1,0)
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
	check(weapon.offset.length()<0.001 and absf(weapon.extension-0.25)<0.001 and absf(weapon.roll)<0.001,
			"hand, arm and roll stay at en garde after Allez")
	check(game.human.c.wrist==Vector2.ZERO and game.human.c.aim==Vector2(0,1.24) and game.human.down.is_empty(),
			"discard old aim, wrist and held buttons")
	game.ref.rules.score = [14,8]
	game.ref.rules.signal_hit(0,game.ref.elapsed_us)
	for i in 790: game._physics_process(World.DT)
	check(game.menu.page=="Results" and game.ref.rules.winner==0,"final touch and salute")
	game.restart()
	check(game.ref.rules.score==[0,0],"rematch")
	check_replays(game)
	game.home()
	check(game.menu.page=="Home" and not game.active,"home")
	print(checks," integration assertions, ",errors," failures")
	game.queue_free()
	await process_frame
	quit(int(errors>0))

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
			check(not clip.playing and clip.first_tick<0 and not game.review_ui.visible,"disabled skips capture and presentation")
			continue
		check(clip.playing and game.review_ui.visible and not game.overlay.visible,"review replaces first-person HUD")
		if not clip.playing: return
		game._process(1./60.)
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
			for i in 900:
				game._physics_process(World.DT)
				if not clip.playing: break
		check(not clip.playing and game.overlay.visible and not game.review_ui.visible,"return from replay by "+outcome)
		check(not game.player.hood.visible and not game.player.jacket.visible and game.arena.signals.visible
				and is_equal_approx(game.camera.fov,game.prefs.data.fov),"restore live camera and first-person kit")
		check(game.ref.phase=="Decision" and game.world.tick==tick and game.ref.rules.remaining==time
				and game.record.history.size()==commands,"world, bout clock and recording frozen through replay")
		for i in 2600:
			game._physics_process(World.DT)
			if game.ref.phase=="Fence": break
		check(game.ref.phase=="Fence" and game.ref.rules.score==[0,1] and clip.first_tick<0,
				"next exchange starts once with a fresh buffer")
