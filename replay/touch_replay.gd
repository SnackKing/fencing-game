extends RefCounted
## Short, in-memory review of solved poses. Playback has its own two bodies
## so the referee, scoring circuit and command recording can all stay paused.
const Body = preload("res://simulation/biomechanics/athlete.gd")
const World = preload("res://simulation/world.gd")
const Contact = preload("res://audio/blade_contact.gd")
enum Format { WIDE, VERTICAL_CUT, VERTICAL_SPLIT }
const PRE_ROLL := 228
const SLOW_TICKS := 60
const CUT_REWIND_TICKS := 120
const SLOW_RATE := .25
const POV_HOLD := .38
const HOLD_SECONDS := 1.2
const VERTICAL_ASPECT := 9./16.
const DIAGONAL_RAD := deg_to_rad(28.)
# Enough for the lead-in plus the scoring box's double-touch window.
const CAPACITY := PRE_ROLL+16

class Pose:
	var joints: Dictionary
	var drive: float
	var breath: float
	var sway: float
	var hand_basis: Basis
	var weapon_basis: Basis
	var blade: PackedVector3Array
	var travel: float

	func capture(body: Body) -> void:
		# Athlete creates a fresh joint dictionary each tick. The blade array
		# is updated in place and must be copied before the next solve.
		joints = body.joints.duplicate()
		drive = body.balance.drive
		breath = body.balance.breath
		sway = body.balance.sway
		hand_basis = body.balance.hand_basis
		weapon_basis = Basis(body.w.right,body.w.up,-body.w.axis)
		blade = body.w.points.duplicate()
		travel = body.w.button.travel

	func copy() -> Pose:
		var p := Pose.new()
		p.joints = joints.duplicate()
		p.drive = drive
		p.breath = breath
		p.sway = sway
		p.hand_basis = hand_basis
		p.weapon_basis = weapon_basis
		p.blade = blade.duplicate()
		p.travel = travel
		return p

	func apply(body: Body) -> void:
		body.joints = joints
		body.balance.drive = drive
		body.balance.breath = breath
		body.balance.sway = sway
		body.balance.hand_basis = hand_basis
		body.w.palm = joints.hand
		body.w.guard = blade[0]
		body.w.right = weapon_basis.x
		body.w.up = weapon_basis.y
		body.w.axis = -weapon_basis.z
		body.w.points = blade
		body.w.button.travel = travel

class Frame:
	var a := Pose.new()
	var b := Pose.new()
	var impact: Contact.Impact

	func copy() -> Frame:
		var f := Frame.new()
		f.a = a.copy()
		f.b = b.copy()
		f.impact = impact
		return f

class Touch:
	var tick: int
	var point: Vector3
	var region: String

	func copy() -> Touch:
		var t := Touch.new()
		t.tick = tick
		t.point = point
		t.region = region
		return t

var frames: Array[Frame] = []
var touches: Array[Touch] = [null,null]
var a: Body
var b: Body
var first_tick := -1
var last_tick := -1
var slow_tick := -1
var cursor := 0.
var hold := 0.
var pov_hold := 0.
var cut_stage := 0
var format := Format.WIDE
var pov_side := 0
var viewer_seat := 0
var loop_playback := false
var paused := false
var starred := false
var playing := false
var awarded := false
var prior_score: Array = [0,0]
var score_after: Array = [0,0]
var touch_number := 0
var a_meta := [1.,1.,false]
var b_meta := [-1.,1.,false]
var tick: int:
	get: return floori(cursor)
var progress: float:
	get:
		return clampf(elapsed_time()/total_duration(),0.,1.)
var speed: float:
	get:
		if format==Format.VERTICAL_CUT:
			return 1. if cut_stage==0 else SLOW_RATE
		return SLOW_RATE if cursor>=slow_tick else 1.

func total_duration() -> float:
	if first_tick<0 or last_tick<first_tick: return 1.
	if format==Format.VERTICAL_CUT:
		var act1 := float(last_tick-first_tick)*World.DT+POV_HOLD
		var rewind := cut_rewind_start()
		var act2 := float(last_tick-rewind)*World.DT/SLOW_RATE+HOLD_SECONDS
		return maxf(0.1,act1+act2)
	var split_t := clampi(slow_tick,first_tick,last_tick)
	var fast_s := float(split_t-first_tick)*World.DT
	var slow_s := float(last_tick-split_t)*World.DT/SLOW_RATE
	return maxf(0.1,fast_s+slow_s+HOLD_SECONDS)

func elapsed_time() -> float:
	if first_tick<0 or last_tick<first_tick: return 0.
	if format==Format.VERTICAL_CUT:
		var act1_move := float(last_tick-first_tick)*World.DT
		if cut_stage==0:
			return clampf(cursor-first_tick,0.,float(last_tick-first_tick))*World.DT+pov_hold
		var rewind := cut_rewind_start()
		return act1_move+POV_HOLD+clampf(cursor-rewind,0.,float(last_tick-rewind))*World.DT/SLOW_RATE+hold
	var split_t := clampi(slow_tick,first_tick,last_tick)
	if cursor<=split_t:
		return maxf(0.,cursor-first_tick)*World.DT
	return float(split_t-first_tick)*World.DT+clampf(cursor-split_t,0.,float(last_tick-split_t))*World.DT/SLOW_RATE+hold

func hit_progress_marks() -> PackedFloat32Array:
	var marks := PackedFloat32Array()
	var total := total_duration()
	if first_tick<0 or last_tick<first_tick or total<=0.: return marks
	if format==Format.VERTICAL_CUT:
		var act1_hit := float(last_tick-first_tick)*World.DT
		var rewind := cut_rewind_start()
		var act2_hit := act1_hit+POV_HOLD+float(last_tick-rewind)*World.DT/SLOW_RATE
		marks.append(clampf(act1_hit/total,0.,1.))
		marks.append(clampf(act2_hit/total,0.,1.))
	else:
		var split_t := clampi(slow_tick,first_tick,last_tick)
		var hit_s := float(split_t-first_tick)*World.DT+float(last_tick-split_t)*World.DT/SLOW_RATE
		marks.append(clampf(hit_s/total,0.,1.))
	return marks

func seek_normalized(ratio: float) -> void:
	if first_tick<0 or last_tick<first_tick: return
	var sec := clampf(ratio,0.,1.)*total_duration()
	if format==Format.VERTICAL_CUT:
		var act1_move := float(last_tick-first_tick)*World.DT
		var rewind := cut_rewind_start()
		var act2_move := float(last_tick-rewind)*World.DT/SLOW_RATE
		if sec<act1_move:
			cut_stage = 0
			cursor = clampf(first_tick+sec/World.DT,first_tick,last_tick)
			pov_hold = 0.
			hold = 0.
		elif sec<act1_move+POV_HOLD:
			cut_stage = 0
			cursor = last_tick
			pov_hold = sec-act1_move
			hold = 0.
		elif sec<act1_move+POV_HOLD+act2_move:
			cut_stage = 1
			pov_hold = 0.
			hold = 0.
			cursor = clampf(rewind+((sec-act1_move-POV_HOLD)*SLOW_RATE)/World.DT,rewind,last_tick)
		else:
			cut_stage = 1
			pov_hold = 0.
			cursor = last_tick
			hold = clampf(sec-act1_move-POV_HOLD-act2_move,0.,HOLD_SECONDS)
	else:
		var split_t := clampi(slow_tick,first_tick,last_tick)
		var fast_s := float(split_t-first_tick)*World.DT
		var slow_s := float(last_tick-split_t)*World.DT/SLOW_RATE
		cut_stage = 0
		pov_hold = 0.
		if sec<fast_s:
			cursor = clampf(first_tick+sec/World.DT,first_tick,split_t)
			hold = 0.
		elif sec<fast_s+slow_s:
			cursor = clampf(split_t+((sec-fast_s)*SLOW_RATE)/World.DT,split_t,last_tick)
			hold = 0.
		else:
			cursor = last_tick
			hold = clampf(sec-fast_s-slow_s,0.,HOLD_SECONDS)
	pose()

func _init() -> void:
	frames.resize(CAPACITY)

func reset() -> void:
	playing = false
	paused = false
	starred = false
	first_tick = -1
	last_tick = -1
	cut_stage = 0
	pov_hold = 0.
	hold = 0.
	touches.fill(null)

func cut_rewind_start() -> int:
	var earliest := last_tick
	for hit in touches:
		if hit: earliest = mini(earliest,hit.tick)
	return maxi(first_tick,earliest-CUT_REWIND_TICKS)

func in_first_person() -> bool:
	return format==Format.VERTICAL_CUT and cut_stage==0

static func infer_contact(attacker: Body,victim: Body) -> Array:
	var tip: Vector3 = attacker.w.tip()
	var contact := attacker.w.load_contact
	if contact.part>=0 and contact.part<Body.TARGET_NAMES.size():
		return [contact.anchor,Body.TARGET_NAMES[contact.part]]
	victim.build_targets()
	var best_part := 6
	var best_gap := INF
	var best_point := tip
	for i in victim.targets.size():
		var cap: Array = victim.targets[i]
		var near := Geometry3D.get_closest_point_to_segment(tip,cap[0],cap[1])
		var gap := near.distance_to(tip)-float(cap[2])
		if gap<best_gap:
			best_gap = gap
			best_part = i
			var dir := tip-near
			best_point = near+dir.normalized()*float(cap[2]) if dir.length_squared()>1e-8 else near
	return [best_point,Body.TARGET_NAMES[best_part]]

func capture(world: World,lights: Array,score: Array,impact: Contact.Impact = null,allow_inferred := false) -> void:
	var index := world.tick%CAPACITY
	if not frames[index]: frames[index] = Frame.new()
	var frame := frames[index]
	frame.a.capture(world.a)
	frame.b.capture(world.b)
	frame.impact = impact
	a_meta = [world.a.side,world.a.hand,world.a.w.french]
	b_meta = [world.b.side,world.b.hand,world.b.w.french]
	if first_tick<0:
		first_tick = world.tick
		prior_score = score.duplicate()
	elif world.tick<first_tick:
		first_tick = world.tick
	for i in 2:
		if not lights[i] or touches[i]: continue
		var weapon := world.a.w if i==0 else world.b.w
		var contact := weapon.load_contact
		if not allow_inferred and (world.hits[i]<0 or contact.part<0): continue
		var hit := Touch.new()
		hit.tick = world.tick
		if world.hits[i]>=0 and contact.part>=0:
			hit.point = contact.anchor
			hit.region = Body.TARGET_NAMES[contact.part]
		else:
			var pair := infer_contact(world.a if i==0 else world.b,world.b if i==0 else world.a)
			hit.point = pair[0]
			hit.region = pair[1]
		touches[i] = hit

func finalize_window(at_tick: int,lights: Array,score: Array,world: World = null) -> bool:
	if first_tick<0: return false
	if world:
		for i in 2:
			if lights[i] and not touches[i]:
				var pair := infer_contact(world.a if i==0 else world.b,world.b if i==0 else world.a)
				var hit := Touch.new()
				hit.tick = at_tick
				hit.point = pair[0]
				hit.region = pair[1]
				touches[i] = hit
	var earliest := at_tick
	last_tick = -1
	for i in 2:
		if not lights[i]: touches[i] = null
		if touches[i]:
			earliest = mini(earliest,touches[i].tick)
			last_tick = maxi(last_tick,touches[i].tick)
	if last_tick<0: return false
	first_tick = maxi(first_tick,earliest-PRE_ROLL)
	slow_tick = earliest-SLOW_TICKS
	awarded = prior_score!=score
	score_after = score.duplicate()
	return frames[first_tick%CAPACITY]!=null and frames[last_tick%CAPACITY]!=null

func begin(world: World,lights: Array,score: Array,mode_format := Format.WIDE,seat := 0) -> bool:
	if not finalize_window(world.tick,lights,score): return false
	a_meta = [world.a.side,world.a.hand,world.a.w.french]
	b_meta = [world.b.side,world.b.hand,world.b.w.french]
	viewer_seat = seat
	pov_side = default_pov_side(seat)
	restart_playback(mode_format)
	return true

func default_pov_side(seat: int) -> int:
	if touches[seat]: return seat
	if touches[1-seat]: return 1-seat
	return seat

func restart_playback(mode_format := -1) -> void:
	if mode_format>=0: format = mode_format
	if not a: a = Body.new(a_meta[0],a_meta[1],a_meta[2])
	if not b: b = Body.new(b_meta[0],b_meta[1],b_meta[2])
	cursor = first_tick
	hold = 0.
	pov_hold = 0.
	cut_stage = 0
	paused = false
	playing = true
	pose()

func clone_clip(number: int,score: Array) -> RefCounted:
	var copy = get_script().new()
	copy.first_tick = first_tick
	copy.last_tick = last_tick
	copy.slow_tick = slow_tick
	copy.awarded = awarded
	copy.starred = starred
	copy.prior_score = prior_score.duplicate()
	copy.score_after = score.duplicate()
	copy.touch_number = number
	copy.a_meta = a_meta.duplicate()
	copy.b_meta = b_meta.duplicate()
	for i in 2:
		copy.touches[i] = touches[i].copy() if touches[i] else null
	for t in range(first_tick,last_tick+1):
		var slot := t%CAPACITY
		if frames[slot]: copy.frames[slot] = frames[slot].copy()
	return copy

func summary(seat := 0) -> String:
	var me_hit := touches[seat]
	var opp_hit := touches[1-seat]
	var who := "Double" if me_hit and opp_hit else ("You" if me_hit else "Opponent")
	var region := ""
	if me_hit and opp_hit: region = me_hit.region+" / "+opp_hit.region
	elif me_hit: region = me_hit.region
	elif opp_hit: region = opp_hit.region
	return ("★  " if starred else "")+"#%02d   %02d–%02d   ·   %s   ·   %s"%[touch_number,score_after[seat],score_after[1-seat],who,region]

func advance(dt: float) -> Contact.Impact:
	if paused: return null
	var previous := tick
	if format==Format.VERTICAL_CUT and cut_stage==0:
		if cursor<last_tick:
			cursor = minf(last_tick,cursor+dt/World.DT)
			return current_impact() if tick!=previous else null
		pov_hold += dt
		if pov_hold>=POV_HOLD:
			cut_stage = 1
			pov_hold = 0.
			cursor = cut_rewind_start()
			hold = 0.
			return current_impact()
		return null
	if cursor<last_tick:
		cursor = minf(last_tick,cursor+dt/World.DT*speed)
	else:
		hold += dt
		if loop_playback and hold>=HOLD_SECONDS:
			restart_playback()
			return current_impact()
	# Playback advances by at most one captured frame per physics tick.
	return current_impact() if tick!=previous else null

func current_impact() -> Contact.Impact:
	var f := frames[tick%CAPACITY]
	return f.impact if f else null

func landed(side: int) -> bool:
	return touches[side]!=null and tick>=touches[side].tick

func pose() -> void:
	var frame := frames[tick%CAPACITY]
	if not frame: return
	frame.a.apply(a)
	frame.b.apply(b)

func blade_at(side: int,at_tick: int) -> PackedVector3Array:
	var frame := frames[clampi(at_tick,first_tick,last_tick)%CAPACITY]
	return frame.a.blade if side==0 else frame.b.blade

func place_pov_camera(camera: Camera3D,side_index: int,vertical := true) -> void:
	var me := a if side_index==0 else b
	var rival := b if side_index==0 else a
	var head: Vector3 = me.joints.head+Vector3(0,0.027,-0.026*me.side)
	camera.position = head
	var focus: Vector3 = rival.joints.chest
	var delta := focus-head
	var base_yaw := PI if me.side<0 else 0.
	var yaw := base_yaw+clampf(atan2(-delta.x*me.side,maxf(0.16,-delta.z*me.side)),-1.08,1.08)
	var pitch := clampf(atan2(delta.y-0.21,maxf(1.3,-delta.z*me.side)),-0.52,-0.325)
	pitch += clampf((0.92-me.joints.hip.y)*0.55,0.,0.21)
	camera.rotation = Vector3(pitch,yaw,0)
	camera.fov = 78. if vertical else 73.

func place_diagonal_camera(camera: Camera3D,reduced: bool) -> void:
	# Rotate ~28° off pure side-on so both glowing masks, bowed blades and
	# tip trails fit full-height inside 9:16 above TikTok/Reels captions.
	var start_tick := cut_rewind_start() if format==Format.VERTICAL_CUT else first_tick
	var opening := frames[start_tick%CAPACITY]
	var finish := frames[last_tick%CAPACITY]
	var start_mid: Vector3 = (opening.a.joints.hip+opening.b.joints.hip)*.5
	var end_mid: Vector3 = (finish.a.joints.hip+finish.b.joints.hip)*.5
	var phase := (cursor-start_tick)/maxf(1.,last_tick-start_tick)
	var mid := (start_mid+end_mid)*.5 if reduced else start_mid.lerp(end_mid,smoothstep(0.,.88,phase))
	mid.y = .70
	var z_sign := -1. if touches[1] and not touches[0] else 1.
	var dist := 5.6
	var cam_pos := mid+Vector3(dist*cos(DIAGONAL_RAD),.78,z_sign*dist*sin(DIAGONAL_RAD))
	var cam_basis := Basis.looking_at(mid-cam_pos,Vector3.UP)
	camera.transform = Transform3D(cam_basis,cam_pos)
	var cam_right := cam_basis.x
	var cam_up := cam_basis.y
	var max_x := 0.72
	var max_up := 1.15
	var max_down := 0.74
	for sample in [frames[tick%CAPACITY],finish]:
		if not sample: continue
		for pose_ref in [sample.a,sample.b]:
			for pt in [pose_ref.joints.head,pose_ref.joints.ftoe,pose_ref.joints.btoe,
					pose_ref.joints.hand,pose_ref.joints.off,pose_ref.blade[0],pose_ref.blade[-1]]:
				var rel: Vector3 = pt-mid
				max_x = maxf(max_x,absf(rel.dot(cam_right)))
				var dy := rel.dot(cam_up)
				max_up = maxf(max_up,dy)
				max_down = maxf(max_down,-dy)
	var zoom := 0. if reduced else smoothstep(.35,1.,phase)
	var req_w := (max_x+lerpf(.42,.26,zoom))*2.
	var req_h := maxf(max_up+.38,max_down+.64)*2.
	var height := maxf(2.95,maxf(req_h,req_w/VERTICAL_ASPECT))
	camera.fov = rad_to_deg(2.*atan(height/(2.*camera.position.distance_to(mid))))

func place_camera(camera: Camera3D,reduced: bool,stage_height_ratio := 1.0) -> void:
	if format==Format.VERTICAL_CUT:
		if cut_stage==0: place_pov_camera(camera,pov_side,true)
		else: place_diagonal_camera(camera,reduced)
		_scale_camera_fov(camera,stage_height_ratio)
		return
	if format==Format.VERTICAL_SPLIT:
		place_diagonal_camera(camera,reduced)
		_scale_camera_fov(camera,stage_height_ratio)
		return
	# Player on screen left, opponent on screen right. Establish the strip
	# first, then bring the action closer as the last quarter second begins.
	var frame_progress := (cursor-first_tick)/maxf(1.,float(last_tick-first_tick))
	var opening := frames[first_tick%CAPACITY]
	var finish := frames[last_tick%CAPACITY]
	var start_mid: Vector3 = (opening.a.joints.hip+opening.b.joints.hip)*.5
	var end_mid: Vector3 = (finish.a.joints.hip+finish.b.joints.hip)*.5
	var span: float = absf(opening.a.joints.hip.z-opening.b.joints.hip.z)
	var width := maxf(5.2,span+2.0)
	var follow := smoothstep(.0,.87,frame_progress)
	var mid := start_mid.lerp(end_mid,follow)
	var zoom := smoothstep(.43,1.,frame_progress)
	if reduced:
		mid = (start_mid+end_mid)*.5
		width += absf(start_mid.z-end_mid.z)
		zoom = 0.
	mid.y = .87
	var angle := 1.9 if touches[1] else 1.32
	camera.position = mid+Vector3(6.2,1.44,angle)
	camera.look_at(mid)
	var height := lerpf(width/1.77778,2.69,zoom)
	camera.fov = rad_to_deg(2.*atan(height/(2.*camera.position.distance_to(mid))))
	_scale_camera_fov(camera,stage_height_ratio)

static func _scale_camera_fov(camera: Camera3D,ratio: float) -> void:
	if ratio>0.1 and ratio<0.999:
		camera.fov = rad_to_deg(2.*atan(tan(deg_to_rad(camera.fov)*.5)/ratio))
