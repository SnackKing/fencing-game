extends RefCounted
const Session = preload("res://network/session.gd")
const Wire = Session.Wire
const Timeline = preload("res://network/timeline.gd")
const Lines = preload("res://tests/parry_lines.gd")
const Command = Wire.Command

func run(check: Callable) -> void:
	var regions := Session.Internet.Regions.new()
	regions.times = {0:123,1:16,2:54}
	check.call(regions.best()==1,"select fastest responding region")
	regions.times.erase(1)
	check.call(regions.best()==2,"skip a failed region")
	var code := Session.Invite.internet("DhKlmnoPqr_st-9876543",124,2)
	check.call(Session.Invite.decode(code).region==2,"join code selects the host's region")
	var server := TCPServer.new()
	if check.call(server.listen(0,"127.0.0.1")==OK,"regional probe fixture"):
		var sites := Session.Internet.Regions.new()
		sites.entries = {0:"127.0.0.1",2:"127.0.0.1"}
		sites.control_port = server.get_local_port()
		sites.start()
		while sites.chosen<0:
			sites.poll()
			OS.delay_msec(2)
		check.call(sites.times.size()==2 and sites.times.has(sites.chosen),"parallel probes reach both configured sites")
		var net := Session.Internet.new()
		net.regions = sites
		net.region = sites.chosen
		net.control_port = sites.control_port
		check.call(net.next_region() and net.region!=sites.chosen and not net.next_region(),"fail over once before sharing a code")
		net.close()
		server.stop()
	var unknown := Session.Internet.new()
	unknown.region = 30
	unknown.start("DhKlmnoPqr_st-9876543")
	check.call(not unknown.error.is_empty() and unknown.lookup<0,"unknown regions cannot direct connections to arbitrary hosts")
	unknown.close()
	discover_local(check)
	for seat in 2: predict(check,seat)
	delayed_quarte(check)
	delayed_touch(check)

func discover_local(check: Callable) -> void:
	# Bind ephemeral loopback ports so this test never broadcasts to the LAN.
	var host := Session.Nearby.new()
	var guest := Session.Nearby.new()
	if not check.call(host.socket.bind(0,"127.0.0.1")==OK and guest.socket.bind(0,"127.0.0.1")==OK,
			"loopback discovery sockets"): return
	host.key = Session.Invite.internet("DhKlmnoPqr_st-9876543",124).to_ascii_buffer()
	guest.challenge = Crypto.new().generate_random_bytes(16)
	guest.until = Time.get_ticks_msec()+1000
	guest.next = guest.until
	guest.socket.set_dest_address("127.0.0.1",host.socket.get_local_port())
	guest.key = Session.Invite.internet("DhKlmnoPqr_st-9876543",125).to_ascii_buffer()
	guest.socket.put_packet(guest.challenge+guest.tag(guest.challenge))
	guest.key = host.key
	guest.socket.put_packet(guest.challenge+guest.tag(guest.challenge))
	while Time.get_ticks_msec()<guest.until and host.socket.get_available_packet_count()<2:
		OS.delay_usec(500)
	host.poll(30000)
	while Time.get_ticks_msec()<guest.until and not guest.socket.get_available_packet_count():
		OS.delay_usec(500)
	check.call(guest.socket.get_available_packet_count()==1 and guest.poll(0)=={"ip":"127.0.0.1","port":30000},
			"only the matching invitation discovers the host")
	host.close()
	guest.close()

func predict(check: Callable,seat: int) -> void:
	var s := Session.new()
	s.seat = seat
	s.state = "Playing"
	s.world = Wire.make_world(0,3)
	s.ref = Wire.Referee.new()
	s.prediction.setup(s.world,seat)
	var server := Wire.make_world(0,3)
	var ref := Wire.Referee.new()
	ref.enter("Fence",.55,"Allez !")
	var data := Wire.frame(server,ref,1,0,seat,0)
	s.receive(data)
	var body := s.prediction.me
	var original := body.center
	var tip := body.w.tip()
	var rival_tip := s.prediction.rival.w.tip()
	var c := Command.new()
	c.move.y = 1.
	c.aim.y = 1.14
	c.extension = 1.
	var extension := body.w.extension
	s.prediction.predict(c,1)
	check.call(body.w.extension>extension and body.phase=="step" and body.w.tip()!=tip,
			"weapon and step respond on the first local input without a reply")
	for i in range(2,33): s.prediction.predict(c,i)
	check.call(body.center!=original and s.world.tick==server.tick and s.prediction.rival.w.tip()==rival_tip
			and s.ref.rules.score==[0,0],"predict only local movement, never referee or opponent")
	# Host changed direction at tick 1. Only the last 12 inputs may be replayed.
	var back := Command.new()
	back.move.y = -1.
	for i in 20:
		back.tick = i
		if seat==0: server.step(back,Command.new())
		else: server.step(Command.new(),back)
	var truth := server.a if seat==0 else server.b
	var frame := Wire.frame(server,ref,21,0,seat,20)
	var bad := frame.duplicate()
	bad.encode_float(bad.size()-Wire.Resume.BYTES+8,NAN)
	s.receive(bad)
	check.call(s.frame==1 and frame.size()<1200,"reject malformed checkpoints before mutating either athlete")
	s.receive(frame)
	for i in 12:
		c.tick = 20+i
		truth.step(c,Wire.World.DT)
	check.call(s.prediction.history.size()==12 and body.center.distance_to(truth.center)<.001
			and body.w.tip().distance_to(truth.w.tip())<.004,"authoritative gait correction and replay of unacknowledged input")
	for i in 120: s.prediction.predict(c,33+i)
	check.call(s.prediction.history.size()==s.prediction.HISTORY,"prediction is bounded if the network stalls")
	ref.enter("Halt",.65,"Halte !")
	s.receive(Wire.frame(server,ref,40,0,seat,0))
	check.call(s.prediction.history.is_empty() and body.center.distance_to(truth.center)<.001,"halt discards speculation")

func delayed_quarte(check: Callable) -> void:
	# Feed the actual left-on-left pistol quarte trace to two simulations.
	# Delay the defender 50 ms, enough for several provisional frames.
	var lines := Lines.new()
	var line := lines.lines[3]
	var capture := lines.setup(line,-1.,-1.)
	var human := Lines.Human.new()
	human.weapon_hand = -1.
	var live := lines.setup(line,-1.,-1.)
	var expected := lines.setup(line,-1.,-1.)
	live.drills = null
	expected.drills = null
	var timeline := Timeline.new()
	timeline.configure(live)
	timeline.begin(0,[100,0])
	var inputs := []
	var load_ticks := 0
	var incoming := false
	var difference := 0.
	var changed := false
	var duration := 395
	for t in range(1,duration+timeline.window+1):
		if t<=duration:
			var pair := lines.advance(capture,human,line,t-1,true)
			var sample: Command = pair[0].copy()
			sample.tick = t
			var attack: Command = pair[1].copy()
			attack.tick = t
			inputs.append([sample,attack])
			timeline.submit(1,attack.copy(),t,t)
		if t>12 and t-12<=duration:
			timeline.submit(0,inputs[t-13][0].copy(),t-12,t)
		if timeline.settle(t):
			var exact: Array = inputs[timeline.through-1]
			for c in timeline.held: c.tick = live.tick
			for c in exact: c.tick = expected.tick
			live.step(timeline.held[0],timeline.held[1])
			expected.step(exact[0],exact[1])
			for c in timeline.held: c.consume_edges()
			if live.collision.normal_force>0: load_ticks += 1
			if live.hits[1]>=0: incoming = true
			difference = maxf(difference,live.b.w.tip().distance_to(expected.b.w.tip()))
		if t%4==0:
			var frozen := live.a.w.points.duplicate()
			var future := timeline.rollback(live,t)
			if frozen!=live.a.w.points: changed = true
			if future.tick!=live.tick+t-timeline.through: changed = true
	check.call(not changed and timeline.corrections>0 and timeline.through==duration,"rollback never mutates committed blades")
	check.call(load_ticks>0 and not incoming and difference<.00001,"50 ms late quarte matches timely physical deflection")
	print("Delayed quarte | loaded ticks ",load_ticks," | max opponent tip difference m ",difference)
	var stale := Command.new()
	stale.tick = 1
	timeline.submit(0,stale,1000,duration+timeline.window+1)
	check.call(timeline.latest[0]>timeline.through and timeline.window<=24,"late commands cannot rewrite committed scores")

# Exercise the actual referee with 125 ms each way. Drop periodic ordinary
# packets while keeping every reliable transition, as ENet would.
class DelayedRoom extends "res://network/room.gd":
	var frames := {}
	func publish(transition: bool) -> void:
		var preview := timeline.rollback(world,clock) if ref.phase=="Fence" else world
		if transition or clock%44:
			frames[clock+30] = Wire.frame(world,ref,clock,sounds,1,timeline.ack[1],preview)
		sounds = 0

func delayed_touch(check: Callable) -> void:
	var room := DelayedRoom.new()
	room.world = Wire.make_world(1,2)
	room.ref = Wire.Referee.new()
	room.ref.enter("Fence",.55,"Allez !")
	room.timeline.configure(room.world)
	room.timeline.begin(0,[0,250])
	var guest := Session.new()
	guest.seat = 1
	guest.world = Wire.make_world(1,2)
	guest.ref = Wire.Referee.new()
	guest.prediction.setup(guest.world,1)
	guest.state = "Playing"
	var attack := Command.new()
	attack.move.y = 1.
	attack.extension = 1.
	attack.aim = Vector2(0.,1.25)
	var stand := Command.new()
	stand.aim = Vector2(-.78,.7)
	var early_score := false
	var peak := 0
	for t in range(1,1100):
		if room.frames.has(t): guest.receive(room.frames[t])
		if guest.ref.phase=="Halt": break
		if guest.ref.phase=="Fence":
			guest.prediction.predict(attack,t)
			peak = maxi(peak,guest.prediction.history.size())
			if guest.ref.rules.score!=[0,0]: early_score = true
		if room.ref.phase=="Fence":
			stand.tick = t
			room.timeline.submit(0,stand.copy(),t,t)
			var stamp := t-30
			if stamp>30 and stamp%2==0 and stamp%26:
				room.timeline.submit(1,Wire.read_input(Wire.input(attack,room.ref.sequence,stamp,stamp)),stamp,t)
		room.simulate()
	check.call(peak>=60 and peak<guest.prediction.HISTORY and room.timeline.window==24,
			"250 ms round trip and dropped snapshots fit the bounded history")
	check.call(not early_score and guest.ref.phase=="Halt" and guest.ref.rules.score==[0,1]
			and guest.ref.rules.score==room.ref.rules.score and guest.prediction.history.is_empty(),
			"only the confirmed touch scores and it clears prediction under delay")
