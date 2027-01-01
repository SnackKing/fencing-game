extends RefCounted
const World = preload("res://simulation/world.gd")
const Command = preload("res://controllers/command.gd")
const Director = preload("res://referee/director.gd")
const Review = preload("res://replay/touch_replay.gd")
const Contact = preload("res://audio/blade_contact.gd")

func run(test: Callable) -> void:
	var clip := Review.new()
	var cue := Contact.Impact.new()
	cue.key = "steel"
	for at_limit in [false,true]:
		clip.reset()
		# Borrow the practice starting distance, then allow both switches to score.
		var world := World.new(2)
		world.drills = null
		var ref := Director.new()
		if at_limit: ref.rules.score = [14,14]
		ref.enter("Fence",.5,"Allez !")
		var a := Command.new()
		var b := Command.new()
		a.aim = Vector2(0.,1.03)
		b.aim = Vector2(0.,1.32)
		var tips := [Vector3.ZERO,Vector3.ZERO]
		for i in 440:
			a.tick = i
			b.tick = i
			if i==270:
				a.extension = 1.
				b.extension = 1.
			ref.step(world,a,b)
			if world.hits[0]>=0: tips[0] = world.a.w.tip()
			if world.hits[1]>=0: tips[1] = world.b.w.tip()
			clip.capture(world,ref.rules.lights,ref.rules.score,cue if world.tick==312 else null)
			if ref.phase=="Halt": break
		test.call(clip.begin(world,ref.rules.lights,ref.rules.score),"physical double reaches replay")
		if not clip.playing or not clip.touches[0] or not clip.touches[1]:
			test.call(false,"both physical switch closures captured")
			return
		test.call(clip.awarded!=at_limit,"double at 14 all receives no point")
		test.call(clip.first_tick==clip.touches[1].tick-Review.PRE_ROLL and clip.first_tick>1,
				"circular buffer keeps the lead-up to the earlier touch")
		test.call(clip.last_tick==clip.touches[0].tick and clip.touches[1].tick<clip.last_tick,
				"stop on the later hit, before the decision")
		test.call(not clip.landed(0) and not clip.landed(1),"both masks dark during replay lead-in")
		for side in 2:
			var hit := clip.touches[side]
			test.call(hit.region=="Torso" and hit.point.is_equal_approx(tips[side]),
					"body region and position at scoring switch closure")
			test.call(clip.blade_at(side,hit.tick)[-1].is_equal_approx(tips[side]),"captured blade survives withdrawal")
		var events := []
		for i in Review.PRE_ROLL-Review.SLOW_TICKS: clip.advance(World.DT)
		test.call(clip.tick==clip.slow_tick and clip.speed==.25,"slow motion begins 250 ms before contact")
		for i in 4: clip.advance(World.DT)
		test.call(clip.tick==clip.slow_tick+1,"quarter speed advances one sample in four ticks")
		var saw_first := false
		for i in 340:
			var sound := clip.advance(World.DT)
			if sound: events.append(sound)
			if clip.tick==clip.touches[1].tick: saw_first = clip.landed(1) and not clip.landed(0)
		test.call(saw_first and clip.landed(0) and clip.landed(1),"each mask lights at its own hit, including 14 all")
		test.call(events==[cue],"play each recorded blade impact once even in slow motion")
		clip.pose()
		test.call(clip.tick==clip.last_tick and clip.hold>0. and clip.a.w.tip().is_equal_approx(tips[0]),
				"held final frame contains the actual scored point")
		if not at_limit:
			var archived: Review = clip.clone_clip(1,[1,1])
			clip.reset()
			test.call(archived.first_tick>1 and archived.last_tick>archived.first_tick and archived.summary(0).contains("Double"),
					"cloned touch buffer survives live buffer reset")
			archived.viewer_seat = 0
			archived.pov_side = 0
			archived.restart_playback(Review.Format.VERTICAL_CUT)
			test.call(archived.cut_stage==0 and archived.in_first_person() and is_equal_approx(archived.speed,1.),
					"9:16 sequential cut opens in 1x first-person mask POV")
			var cam := Camera3D.new()
			archived.place_camera(cam,false)
			var eye: Vector3 = archived.a.joints.head+Vector3(0,0.027,-0.026*archived.a.side)
			test.call(cam.position.is_equal_approx(eye) and is_equal_approx(cam.fov,78.),
					"Act 1 camera locks to fencer mask POV")
			var total_act1: int = archived.last_tick-archived.first_tick
			for step_i in total_act1:
				archived.advance(World.DT)
			test.call(archived.tick==archived.last_tick and archived.cut_stage==0,
					"Act 1 runs full exchange at 1x live speed")
			for step_i in ceili(Review.POV_HOLD/World.DT)+1:
				archived.advance(World.DT)
			test.call(archived.cut_stage==1 and not archived.in_first_person()
					and archived.tick==archived.cut_rewind_start() and is_equal_approx(archived.speed,Review.SLOW_RATE),
					"hard cut rewinds into quarter-speed 3/4 close-up")
			archived.pose()
			archived.place_camera(cam,false)
			var finish_frame = archived.frames[archived.last_tick%Review.CAPACITY]
			var start_frame = archived.frames[archived.cut_rewind_start()%Review.CAPACITY]
			var mid: Vector3 = (start_frame.a.joints.hip+start_frame.b.joints.hip)*.5
			mid.y = .70
			var offset: Vector3 = cam.position-mid
			var angle := atan2(absf(offset.z),offset.x)
			test.call(is_equal_approx(angle,Review.DIAGONAL_RAD) and rad_to_deg(angle)>=25. and rad_to_deg(angle)<=30.,
					"9:16 close-up rotates ~28 degrees off pure side-on")
			test.call(finish_frame!=null and cam.fov>15. and cam.fov<85.,"9:16 diagonal framing computes valid vertical FOV")
			archived.loop_playback = true
			for step_i in 1200:
				archived.advance(World.DT)
				if archived.cut_stage==0 and archived.tick==archived.first_tick: break
			test.call(archived.cut_stage==0 and archived.tick==archived.first_tick,"looping director restarts sequential cut cleanly")
			cam.free()
		else:
			clip.reset()
		test.call(not clip.begin(world,ref.rules.lights,ref.rules.score),"stale lights cannot trigger another replay")
	clip.reset()
	var w := World.new()
	w.hits[1] = 0.
	w.b.w.load_contact.part = 8
	clip.capture(w,[false,true],[0,0])
	test.call(not clip.begin(w,[false,false],[0,0]),"annulled light suppresses replay")
	# Online client settlement can arrive on a frame without local world.hits>=0.
	clip.reset()
	var online_w := World.new(2)
	online_w.drills = null
	for i in 12:
		var cmd := Command.new()
		cmd.tick = i
		cmd.extension = 1.
		online_w.step(cmd,Command.new())
		clip.capture(online_w,[i==11,false],[1 if i==11 else 0,0],null,true)
	test.call(clip.finalize_window(online_w.tick,[true,false],[1,0],online_w) and clip.awarded and clip.touches[0]!=null and not clip.touches[0].region.is_empty(),
			"online touch archive infers contact region without wire changes")
