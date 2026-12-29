extends RefCounted
## Rebuild both fencers from the same authoritative tick. Only the room's
## referee can light a lamp, change the clock or award a touch.
const World = preload("res://simulation/world.gd")
const Command = World.Command
const HISTORY := 80
var history: Array[Command] = []
var stamps: Array[int] = []
var confirmed := 0
var through := 0
var cursor := 0
var local := Command.new()
var remote := Command.new()
var remote_updates := {}
var last_remote := 0
var me: World.Athlete
var rival: World.Athlete
var world: World
var seat := 0
var smoothing := preload("res://network/corrections.gd").new()

func setup(w: World,index: int) -> void:
	world = w
	seat = index
	me = w.a if seat==0 else w.b
	rival = w.b if seat==0 else w.a
	smoothing.setup(rival)

func clear() -> void:
	history.clear()
	stamps.clear()
	remote_updates.clear()
	confirmed = 0
	cursor = 0
	smoothing.clear()

func reconcile(state: Dictionary,target: int) -> void:
	confirmed = state.ack
	through = state.through
	while history and history[0].tick<=confirmed:
		history.pop_front()
		stamps.pop_front()
	local = state.local
	remote = state.remote
	remote_updates = state.updates
	last_remote = state.last
	cursor = through
	# A command that arrived after the settlement deadline is applied at
	# the next open tick, exactly as it is on the host.
	for i in stamps.size():
		if stamps[i]>through: break
		stamps[i] = through+1
	advance_to(target)

func predict(c: Command,serial: int,at: int,now: int) -> void:
	if history.size()>=HISTORY: return
	var sample: Command = c.copy()
	sample.tick = serial
	history.append(sample)
	stamps.append(at)
	advance_to(now)

func advance_to(target: int) -> void:
	if cursor>=target: return
	var i := maxi(0,stamps.bsearch(cursor+1))
	while cursor<mini(target,through+HISTORY):
		cursor += 1
		while i<stamps.size() and stamps[i]<=cursor:
			var next: Command = history[i].copy()
			next.merge_edges(local)
			local = next
			i += 1
		if remote_updates.has(cursor):
			remote = remote_updates[cursor]
			last_remote = cursor
		elif cursor-last_remote>=60:
			remote = Command.new()
		local.tick = world.tick
		remote.tick = world.tick
		if seat==0: world.step(local,remote)
		else: world.step(remote,local)
		local.consume_edges()
		remote.consume_edges()
