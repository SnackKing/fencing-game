extends RefCounted
const Session = preload("res://network/session.gd")
const Wire = Session.Wire
const Timeline = preload("res://network/timeline.gd")
const Lines = preload("res://tests/parry_lines.gd")
const Command = Wire.Command

func run(check: Callable) -> void:
	check_connection_display(check)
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
	display_correction(check)
	buffered_inputs(check)
	delayed_quarte(check)
	delayed_touch(check)

func check_connection_display(check: Callable) -> void:
	var s := Session.new()
	s.internet = Session.Internet.new()
	s.seat = 1
	check.call(s.connection_step().contains("service"),"show service lookup before direct negotiation")
	s.internet.registered = true
	check.call(s.connection_step().contains("direct"),"direct route attempt")
	s.internet.relayed = true
	check.call(s.connection_step().contains("relay") and s.lobby_quality().contains("Measuring"),"relay attempt before first ping")
	s.ping_ms = 110
	if Session.Link.available(): check.call(s.quality_advice().contains("direct"),"relay upgrade advice")
	s.internet.relayed = false
	for sample in [[59,"Good"],[60,"Fair"],[99,"Fair"],[100,"High delay"]]:
		s.ping_ms = sample[0]
		check.call(s.lobby_quality().contains(sample[1]) and s.lobby_quality().contains("Direct P2P"),"show grade and route at %d ms"%s.ping_ms)
	check.call(s.quality_advice().contains("downloads"),"actionable high ping help")
	s.close()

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
	s.prediction.predict(c,1,2,2)
	check.call(body.w.extension>extension and body.phase=="step" and body.w.tip()!=tip,
			"weapon and step respond on the first local input without a reply")
	for i in range(2,33): s.prediction.predict(c,i,i+1,i+1)
	check.call(body.center!=original and s.world.tick==32 and s.prediction.rival.w.tip()!=rival_tip
			and s.ref.rules.score==[0,0],"both fencers advance together without changing the referee")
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
	check.call(s.frame==1 and Wire.pack(frame).size()<1400,"reject malformed checkpoints before mutating either athlete")
	s.host_time = 33
	s.leg_ms = 100
	s.receive(frame)
	for i in 12:
		c.tick = 20+i
		truth.step(c,Wire.World.DT)
	check.call(s.prediction.history.size()==12 and body.center.distance_to(truth.center)<.001
			and body.w.tip().distance_to(truth.w.tip())<.004,"authoritative gait correction and replay of unacknowledged input")
	for i in 120: s.prediction.predict(c,33+i,34+i,34+i)
	check.call(s.prediction.history.size()==s.prediction.HISTORY,"prediction is bounded if the network stalls")
	ref.enter("Halt",.65,"Halte !")
	s.receive(Wire.frame(server,ref,40,0,seat,0))
	check.call(s.prediction.history.is_empty() and body.center.distance_to(truth.center)<.001,"halt discards speculation")

func display_correction(check: Callable) -> void:
	var s := Session.new()
	s.world = Wire.make_world(0,3)
	s.prediction.setup(s.world,0)
	var rival := s.world.b
	var filter := s.prediction.smoothing
	var physical := rival.w.tip()
	var hand: Vector3 = rival.joints.hand
	var old := rival.joints.duplicate()
	old.hand += Vector3.RIGHT*.08
	var points := rival.w.points.duplicate()
	points[-1] += Vector3.RIGHT*.08
	filter.correct(rival,old,points)
	var display := filter.display(rival,.029)
	check.call(is_equal_approx(display.w.tip().distance_to(physical),.035)
			and is_equal_approx(display.joints.hand.distance_to(hand),.045)
			and rival.w.tip()==physical and rival.joints.hand==hand,
			"corrections are bounded and never change the physical blade or hand")
	var remaining := filter.display(rival,.029).w.tip().distance_to(physical)
	check.call(remaining>.012 and remaining<.014,"the display offset decays over real render time")
	old.hip += Vector3.RIGHT*.13
	filter.correct(rival,old,points)
	check.call(filter.display(rival,.016)==rival,"large position resets bypass correction smoothing")

func buffered_inputs(check: Callable) -> void:
	var room := Session.Room.new()
	room.ref = Wire.Referee.new()
	room.ref.enter("Fence",0.,"")
	room.timeline.begin(0,[0,0])
	var c := Command.new()
	var bundle: Array[PackedByteArray] = []
	for i in range(1,5):
		c.lunge = i==1
		bundle.append(Wire.input(c,room.ref.sequence,i,i+Wire.BUFFER))
	# The first transmission containing the lunge was lost.
	room.clock = 3
	room.accept_bundle(0,Wire.bundle(bundle))
	room.accept_bundle(0,Wire.bundle(bundle))
	var presses := []
	for t in range(1,10):
		if room.timeline.settle(t):
			if room.timeline.held[0].lunge: presses.append(room.timeline.through)
			room.timeline.held[0].consume_edges()
	check.call(presses==[3] and room.timeline.ack[0]==4,"dropped and repeated bundles deliver a buffered lunge exactly once")
	for seat in 2:
		room.timeline.begin(0,[80,80])
		room.serial = [0,0]
		var history: Array[PackedByteArray] = []
		var attempts := 0
		var actor := Wire.World.Athlete.new(1. if seat==0 else -1.,1.)
		for t in range(1,450):
			room.clock = t
			var stamp := t-8
			if stamp>0:
				var action := Command.new()
				action.fleche = stamp==1
				action.fleche_held = stamp<155
				history.append(Wire.input(action,room.ref.sequence,stamp,stamp+Wire.BUFFER))
				if history.size()>Wire.REDUNDANCY: history.pop_front()
				if stamp%2==0 and stamp!=156:
					var packet := Wire.bundle(history)
					room.accept_bundle(seat,packet)
					room.accept_bundle(seat,packet)
			if room.timeline.settle(t):
				var motor := room.timeline.held[seat]
				if motor.fleche: attempts += 1
				actor.step(motor,Wire.World.DT)
				motor.consume_edges()
			if t==157: check.call(actor.sprinting and not actor.stop_requested,"delayed flèche survives initial crossover")
			if t==175: check.call(actor.stop_requested,"a redundant G release brakes after a lost bundle")
		check.call(attempts==1 and actor.phase=="ready","redundant launch and brake delivered once for each seat")
	var link := Session.Link.new()
	check.call(link.permitted("candidate:1 1 UDP 1 2001:db8::1 31000 typ host")
			and not link.permitted("candidate:1 1 UDP 1 fe80::1 31000 typ host")
			and not link.permitted("candidate:1 1 UDP 1 192.168.0.4 31000 typ host"),
			"allow global IPv6 candidates and withhold local addresses")
	var s := Session.new()
	s.host_time = 100
	s.prediction.stamps.assign([98,99,100,101,102])
	s.align_clock(76,false)
	check.call(s.prediction.stamps==[74,75,76,77,78],"route upgrade preserves pending input spacing")
	s.align_clock(79,false)
	s.align_clock(80,false)
	check.call(s.host_time==77,"only one tick of drift correction within a frame burst")

func delayed_quarte(check: Callable) -> void:
	# A left-on-left pistol quarte and immediate opposition riposte. The
	# delayed defender loses a packet in the sweep and one during the return.
	var lines := Lines.new()
	var line := lines.lines[3]
	var capture := lines.setup(line,-1.,-1.)
	var human := Lines.Human.new()
	human.weapon_hand = -1.
	var live := lines.setup(line,-1.,-1.)
	var expected := lines.setup(line,-1.,-1.)
	var timely := lines.setup(line,-1.,-1.)
	timely.drills = null
	live.drills = null
	expected.drills = null
	var room := Session.Room.new()
	room.ref = Wire.Referee.new()
	room.ref.enter("Fence",0.,"")
	var timeline := room.timeline
	timeline.begin(0,[100,0])
	var inputs := []
	var load_ticks := 0
	var incoming := false
	var difference := 0.
	var network_difference := 0.
	var changed := false
	var duration := 530
	var hit := -1
	var expected_hit := -1
	var bundles := {}
	var batch: Array[PackedByteArray] = []
	var future := Wire.make_world(1,1)
	var predict_client := Session.new().prediction
	predict_client.setup(future,0)
	var received_inputs := 0
	for t in range(1,duration+timeline.window+1):
		if t<=duration:
			var i := t-1
			if i==365: human.event(Lines.Controls.mouse(MOUSE_BUTTON_LEFT))
			if i>=365 and i<389 and (i-365)%4==0:
				lines.drag(human,(Vector2(0,1.25)-human.c.aim)/(6.-(i-365)/4.))
			var pair := lines.advance(capture,human,line,i,true)
			var sample: Command = pair[0].copy()
			var attack: Command = pair[1].copy()
			attack.tick = t
			inputs.append([sample,attack])
			timeline.submit(1,attack.copy(),t,t)
			batch.append(Wire.input(sample,room.ref.sequence,t,t))
			if batch.size()>Wire.REDUNDANCY: batch.pop_front()
			# Commands have a two-tick lead on the target simulation tick.
			if t%2==0 and t not in [296,366]: bundles[t+12-Wire.BUFFER] = Wire.bundle(batch)
			predict_client.predict(sample,t,t,t)
		if bundles.has(t):
			room.clock = t-1
			room.accept_bundle(0,bundles[t])
		if timeline.settle(t):
			var exact: Array = inputs[timeline.through-1]
			for c in timeline.held: c.tick = live.tick
			for c in exact: c.tick = expected.tick
			live.step(timeline.held[0],timeline.held[1])
			expected.step(exact[0],exact[1])
			var serialized := Wire.read_input(Wire.input(exact[0],1,0,timely.tick))
			timely.step(serialized,exact[1])
			network_difference = maxf(network_difference,live.b.w.tip().distance_to(timely.b.w.tip()))
			for c in timeline.held: c.consume_edges()
			if live.collision.normal_force>0: load_ticks += 1
			if live.hits[1]>=0: incoming = true
			if live.hits[0]>=0 and hit<0: hit = timeline.through
			if expected.hits[0]>=0 and expected_hit<0: expected_hit = timeline.through
			difference = maxf(difference,live.b.w.tip().distance_to(expected.b.w.tip()))
		if t%4==0:
			var frozen := live.a.w.points.duplicate()
			timeline.shown = t
			var details := {}
			var ref := Wire.Referee.new()
			var frame := Wire.frame(live,room.ref,t,0,0,timeline.ack[0],timeline)
			var packed := Wire.pack(frame)
			if packed[0]==Wire.PACKED: frame = Wire.unpack(packed)
			if not Wire.apply(frame,future,ref,0,details):
				check.call(false,"decode two-athlete checkpoint")
				return
			received_inputs += details.updates.size()
			predict_client.reconcile(details,t)
			if frozen!=live.a.w.points or future.tick!=live.tick+t-timeline.through: changed = true
	check.call(not changed and timeline.corrections>0 and timeline.through==duration and received_inputs>0,
			"two-body replay uses opponent inputs and never mutates committed blades")
	check.call(load_ticks>0 and not incoming and network_difference<.00001,"50 ms late quarte matches timely physical deflection")
	check.call(difference<.0001,"wire precision keeps the opponent tip within 0.1 mm of the unencoded offline trace")
	check.call(hit>365 and expected_hit==hit,"opposition riposte lands at the offline tick after two packet drops")
	print("Delayed quarte | loaded ticks ",load_ticks," | max opponent tip difference m ",difference," | delay alone m ",network_difference," | riposte ",hit," vs ",expected_hit)
	var stale := Command.new()
	stale.tick = 1
	timeline.submit(0,stale,1000,duration+timeline.window+1)
	check.call(timeline.latest[0]>timeline.through and timeline.window<=24,"late commands cannot rewrite committed scores")

# Exercise the actual referee with 125 ms each way. Drop periodic ordinary
# packets while keeping every reliable transition, as ENet would.
class DelayedRoom extends "res://network/room.gd":
	var frames := {}
	func publish(transition: bool) -> void:
		timeline.shown = clock
		if transition or clock%44:
			frames[clock+30] = Wire.frame(world,ref,clock,sounds,1,timeline.ack[1],timeline)
		sounds = 0

func delayed_touch(check: Callable) -> void:
	var room := DelayedRoom.new()
	room.world = Wire.make_world(1,2)
	room.ref = Wire.Referee.new()
	room.ref.enter("Fence",.55,"Allez !")
	room.timeline.begin(0,[0,250])
	var guest := Session.new()
	guest.seat = 1
	guest.world = Wire.make_world(1,2)
	guest.ref = Wire.Referee.new()
	guest.prediction.setup(guest.world,1)
	guest.state = "Playing"
	guest.leg_ms = 250
	var attack := Command.new()
	attack.move.y = 1.
	attack.extension = 1.
	attack.aim = Vector2(0.,1.25)
	var stand := Command.new()
	stand.aim = Vector2(-.78,.7)
	var early_score := false
	var peak := 0
	for t in range(1,1100):
		guest.host_time += 1
		if room.frames.has(t): guest.receive(room.frames[t])
		if guest.ref.phase=="Halt": break
		if guest.ref.phase=="Fence":
			guest.prediction.predict(attack,t,t+2,t)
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
