extends RefCounted
## Both clients simulate ahead of the room's last committed tick.
## Late commands can change that interval only. The referee evaluates each
## settled pair exactly once, so a correction cannot retract an awarded touch.
const World = preload("res://simulation/world.gd")
const Command = World.Command
const MAX_TICKS := 24 # 100 ms at 240 Hz
var through := 0
var window := 0
var pending := [{},{}]
var held: Array[Command] = [Command.new(),Command.new()]
var ack := [0,0]
var last := [0,0]
var latest := [0,0]
var age := [0,0]
var shown := 0
var corrections := 0

func begin(clock: int,rtt: Array) -> void:
	through = clock
	shown = clock
	for i in 2:
		age[i] = clampi(ceili(maxi(0,rtt[i])*.0005/World.DT)+2,2,MAX_TICKS)
		held[i] = Command.new()
		ack[i] = 0
		last[i] = clock
		latest[i] = clock
		pending[i].clear()
	window = age.max()

func submit(i: int,c: Command,serial: int,now: int) -> void:
	var low := maxi(through+1,maxi(latest[i],now-age[i]))
	var stamp := clampi(c.tick,low,now+2)
	if pending[i].has(stamp): c.merge_edges(pending[i][stamp][0])
	pending[i][stamp] = [c,serial]
	latest[i] = stamp
	if stamp<=shown: corrections += 1

func settle(clock: int) -> bool:
	if clock-through<=window: return false
	through += 1
	for i in 2:
		if pending[i].has(through):
			var entry: Array = pending[i][through]
			held[i] = entry[0]
			ack[i] = entry[1]
			last[i] = through
			pending[i].erase(through)
		elif through-last[i]==60: held[i] = Command.new()
	return true
