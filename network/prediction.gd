extends RefCounted
## Rendering only. The referee, score and opponent are never advanced by
## client prediction. Rewind the local athlete on authoritative frames and
## replay only input samples the host has not yet acknowledged.
const World = preload("res://simulation/world.gd")
const Weapon = World.Athlete.Weapon
const Command = World.Command
const HISTORY := 80 # one third of a second, then stop extrapolating
var history: Array[Command] = []
var confirmed := 0
var simulated := 0
var proxy: Weapon
var me: World.Athlete
var rival: World.Athlete
var world: World

func setup(w: World,seat: int) -> void:
	world = w
	me = w.a if seat==0 else w.b
	rival = w.b if seat==0 else w.a
	proxy = Weapon.new(rival.side,rival.hand,rival.w.french)

func clear() -> void:
	history.clear()
	confirmed = 0

func reconcile(ack: int) -> void:
	confirmed = ack
	while history and history[0].tick<=ack: history.pop_front()
	simulated = world.tick
	rival.build_targets()
	var src := rival.w
	proxy.points = src.points.duplicate()
	proxy.guard = src.guard
	proxy.palm = src.palm
	proxy.axis = src.axis
	proxy.right = src.right
	proxy.up = src.up
	proxy.roll = src.roll
	proxy.angle = Vector2(atan2(src.axis.x*src.side,-src.axis.z*src.side),asin(clampf(src.axis.y,-1,1)))
	proxy.beam.bend = Vector2.ZERO
	proxy.beam.pending = Vector2.ZERO
	proxy.beam.response = me.w.beam.response
	proxy.beam.profile.fill(Vector2.ZERO)
	proxy.beam.drive.fill(Vector2.ZERO)
	proxy.omega = Vector2.ZERO
	proxy.recoil_velocity = Vector3.ZERO
	for sample in history: advance(sample)

func predict(c: Command,serial: int) -> void:
	if history.size()>=HISTORY: return
	var sample: Command = c.copy()
	sample.tick = serial
	history.append(sample)
	advance(sample)

func advance(sample: Command) -> void:
	var serial := sample.tick
	sample.tick = simulated
	me.step(sample,World.DT)
	sample.tick = serial
	simulated += 1
	# Resolve pressure against a disposable copy of the remote blade.
	# Only the host knows what the other fencer actually did in this interval.
	if me.w.guard.distance_squared_to(proxy.guard)<3.61:
		proxy.old = proxy.points.duplicate()
		if me==world.a: world.collision.solve(me.w,proxy,World.DT)
		else: world.collision.solve(proxy,me.w,World.DT)
	world.target_test.sample(me,rival,World.DT)
