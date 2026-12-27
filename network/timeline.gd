extends RefCounted
## A short speculative simulation runs ahead of the last committed tick.
## Late commands can change that interval only. The referee evaluates each
## settled pair exactly once, so a correction cannot retract an awarded touch.
const World = preload("res://simulation/world.gd")
const Command = World.Command
const MAX_TICKS := 24 # 100 ms at 240 Hz
var preview: World
var through := 0
var window := 0
var pending := [{},{}]
var held: Array[Command] = [Command.new(),Command.new()]
var ack := [0,0]
var last := [0,0]
var latest := [0,0]
var age := [0,0]
var copies := []
var shown := 0
var corrections := 0

func configure(world: World) -> void:
	preview = World.new(-1,world.a.hand,world.a.w.french,world.b.hand,world.b.w.french)
	# Copy live scalar and vector fields locally, never deserialize names or
	# objects from packets. Immutable beam tables stay on their own instance.
	for i in 2:
		var a := world.a if i==0 else world.b
		var b := preview.a if i==0 else preview.b
		for pair in [[a,b],[a.load_state,b.load_state],[a.balance,b.balance],[a.w,b.w],
				[a.w.beam,b.w.beam],[a.w.button,b.w.button],[a.w.load_contact,b.w.load_contact]]:
			var fields := []
			for field in pair[0].get_property_list():
				if not (field.usage & PROPERTY_USAGE_SCRIPT_VARIABLE): continue
				if field.name in ["stopped","shape","residual","tangents","joints","targets","old","points","profile"]: continue
				if pair[0]==a.w.beam and field.name=="drive": continue
				if typeof(pair[0].get(field.name))!=TYPE_OBJECT: fields.append(field.name)
			copies.append([pair[0],pair[1],fields])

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
	var stamp := clampi(c.tick,low,now)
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

func rollback(world: World,clock: int) -> World:
	if through>=clock: return world
	for item in copies:
		for key in item[2]: item[1].set(key,item[0].get(key))
	for i in 2:
		var src := world.a.w if i==0 else world.b.w
		var dest := preview.a.w if i==0 else preview.b.w
		dest.points = src.points.duplicate()
		dest.beam.profile = src.beam.profile.duplicate()
		dest.beam.drive = src.beam.drive.duplicate()
	preview.tick = world.tick
	var pair := [held[0].copy(),held[1].copy()]
	var updated := last.duplicate()
	for t in range(through+1,clock+1):
		for i in 2:
			if pending[i].has(t):
				pair[i] = pending[i][t][0].copy()
				updated[i] = t
			elif t-updated[i]==60: pair[i] = Command.new()
			pair[i].tick = preview.tick
		preview.step(pair[0],pair[1])
		for c in pair: c.consume_edges()
	shown = clock
	return preview
