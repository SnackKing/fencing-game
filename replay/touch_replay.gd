extends RefCounted
## Short, in-memory review of solved poses. Playback has its own two bodies
## so the referee, scoring circuit and command recording can all stay paused.
const Body = preload("res://simulation/biomechanics/athlete.gd")
const World = preload("res://simulation/world.gd")
const Contact = preload("res://audio/blade_contact.gd")
const PRE_ROLL := 228
const SLOW_TICKS := 60
const SLOW_RATE := .25
const HOLD_SECONDS := 1.2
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
		joints = body.joints
		drive = body.balance.drive
		breath = body.balance.breath
		sway = body.balance.sway
		hand_basis = body.balance.hand_basis
		weapon_basis = Basis(body.w.right,body.w.up,-body.w.axis)
		blade = body.w.points.duplicate()
		travel = body.w.button.travel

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

class Touch:
	var tick: int
	var point: Vector3
	var region: String

var frames: Array[Frame] = []
var touches: Array[Touch] = [null,null]
var a: Body
var b: Body
var first_tick := -1
var last_tick := -1
var slow_tick := -1
var cursor := 0.
var hold := 0.
var playing := false
var awarded := false
var prior_score: Array
var tick: int:
	get: return floori(cursor)
var progress: float:
	get: return (cursor-first_tick)/maxf(1.,last_tick-first_tick)
var speed: float:
	get: return SLOW_RATE if cursor>=slow_tick else 1.

func _init() -> void:
	frames.resize(CAPACITY)

func reset() -> void:
	playing = false
	first_tick = -1
	last_tick = -1
	touches.fill(null)

func capture(world: World,lights: Array,score: Array,impact: Contact.Impact = null) -> void:
	var index := world.tick%CAPACITY
	if not frames[index]: frames[index] = Frame.new()
	var frame := frames[index]
	frame.a.capture(world.a)
	frame.b.capture(world.b)
	frame.impact = impact
	if first_tick<0:
		first_tick = world.tick
		prior_score = score.duplicate()
	for i in 2:
		if world.hits[i]<0 or not lights[i] or touches[i]: continue
		var weapon := world.a.w if i==0 else world.b.w
		var contact := weapon.load_contact
		if contact.part<0: continue
		var hit := Touch.new()
		hit.tick = world.tick
		hit.point = contact.anchor
		hit.region = Body.TARGET_NAMES[contact.part]
		touches[i] = hit

func begin(world: World,lights: Array,score: Array) -> bool:
	var earliest := world.tick
	for i in 2:
		if not lights[i]: touches[i] = null
		if touches[i]:
			earliest = mini(earliest,touches[i].tick)
			last_tick = maxi(last_tick,touches[i].tick)
	if last_tick<0: return false
	first_tick = maxi(first_tick,earliest-PRE_ROLL)
	slow_tick = earliest-SLOW_TICKS
	cursor = first_tick
	hold = 0.
	awarded = prior_score!=score
	a = Body.new(world.a.side,world.a.hand,world.a.w.french)
	b = Body.new(world.b.side,world.b.hand,world.b.w.french)
	playing = true
	pose()
	return true

func advance(dt: float) -> Contact.Impact:
	var previous := tick
	if cursor<last_tick:
		cursor = minf(last_tick,cursor+dt/World.DT*speed)
	else:
		hold += dt
	# Playback advances by at most one captured frame per physics tick.
	return current_impact() if tick!=previous else null

func current_impact() -> Contact.Impact:
	return frames[tick%CAPACITY].impact

func landed(side: int) -> bool:
	return touches[side]!=null and tick>=touches[side].tick

func pose() -> void:
	var frame := frames[tick%CAPACITY]
	frame.a.apply(a)
	frame.b.apply(b)

func blade_at(side: int,at_tick: int) -> PackedVector3Array:
	var frame := frames[maxi(first_tick,at_tick)%CAPACITY]
	return frame.a.blade if side==0 else frame.b.blade

func place_camera(camera: Camera3D,reduced: bool) -> void:
	# Player on screen left, opponent on screen right. Establish the strip
	# first, then bring the action closer as the last quarter second begins.
	var opening := frames[first_tick%CAPACITY]
	var finish := frames[last_tick%CAPACITY]
	var start_mid: Vector3 = (opening.a.joints.hip+opening.b.joints.hip)*.5
	var end_mid: Vector3 = (finish.a.joints.hip+finish.b.joints.hip)*.5
	var span: float = absf(opening.a.joints.hip.z-opening.b.joints.hip.z)
	var width := maxf(5.2,span+2.0)
	var follow := smoothstep(.0,.87,progress)
	var mid := start_mid.lerp(end_mid,follow)
	var zoom := smoothstep(.43,1.,progress)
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
