extends RefCounted
## Minimal local protocol fixture. Never contacts a public server.
const Session = preload("res://network/session.gd")
const LOOP := "127.0.0.1"
const IDS := ["A-b_cDeFgHiJkLmNopQrS","QrstuvWxYZ0123456789Z"]
var control := TCPServer.new()
var registrar := PacketPeerUDP.new()
var relay := [PacketPeerUDP.new(),PacketPeerUDP.new()]
var peers: Array[StreamPeerTCP] = []
var buffers := ["",""]
var ports := [0,0]
var attempts := 0
var block_direct := false
var host := Session.new()
var guest := Session.new()

func open() -> bool:
	if control.listen(0,LOOP)!=OK or registrar.bind(0,LOOP)!=OK: return false
	for endpoint in relay:
		if endpoint.bind(0,LOOP)!=OK: return false
	for player in [host,guest]:
		player.allow_nearby = false
		player.local_test = true
		player.internet = Session.Internet.new()
		player.internet.directory = LOOP
		player.internet.control_port = control.get_local_port()
		player.internet.register_port = registrar.get_local_port()
	return true

func reply(index: int,line: String) -> void:
	peers[index].put_data((line+"\n").to_ascii_buffer())

func parse(i: int,line: String) -> void:
	if line=="register-host":
		reply(i,"set-oid "+IDS[i])
		reply(i,"set-pid test-%d"%i)
	elif line=="connect "+IDS[0]:
		attempts += 1
		for j in 2:
			# A silent endpoint causes a genuine direct ENet timeout.
			var port: int = registrar.get_local_port() if block_direct else ports[1-j]
			reply(j,"connect %s:%d"%[LOOP,port])
	elif line=="connect-relay "+IDS[0]:
		attempts += 1
		for j in 2: reply(j,"connect-relay %d"%relay[j].get_local_port())

func tick() -> void:
	if control.is_connection_available(): peers.append(control.take_connection())
	for i in peers.size():
		var stream := peers[i]
		stream.poll()
		var count := stream.get_available_bytes()
		if count: buffers[i] += stream.get_string(count)
		while buffers[i].contains("\n"):
			var pos: int = buffers[i].find("\n")
			parse(i,buffers[i].left(pos))
			buffers[i] = buffers[i].substr(pos+1)
	for n in registrar.get_available_packet_count():
		var packet := registrar.get_packet()
		for i in 2:
			if packet!=("test-%d"%i).to_ascii_buffer(): continue
			ports[i] = registrar.get_packet_port()
			registrar.set_dest_address(LOOP,ports[i])
			registrar.put_packet("OK".to_ascii_buffer())
	for i in 2:
		for n in relay[i].get_available_packet_count():
			var packet: PackedByteArray = relay[i].get_packet()
			relay[1-i].set_dest_address(LOOP,ports[1-i])
			relay[1-i].put_packet(packet)
	host.tick()
	guest.tick()

func until(condition: Callable) -> bool:
	var stop := Time.get_ticks_msec()+5000
	while Time.get_ticks_msec()<stop:
		tick()
		if condition.call(): return true
		if host.error or guest.error: break
		OS.delay_usec(500)
	return false

func run(check: Callable,blocked: bool) -> void:
	block_direct = blocked
	if not check.call(open(),"local rendezvous fixture"): return
	host.career.rating = 1300
	host.career.wins = 5
	guest.career.rating = 1100
	guest.career.losses = 4 if blocked else 5
	host.start_internet(1)
	if not check.call(until(func(): return host.state=="Lobby"),"register host before publishing an invitation"): return
	var code := host.code
	check.call(code.begins_with(IDS[0]+".") and not code.contains("test-") and not code.contains(LOOP),
			"share only public ID, room token and check digit")
	guest.join(" "+code+"\n",2)
	if not check.call(until(func(): return guest.state=="Lobby" and host.gear[1]==2),"join internet game by code"): return
	check.call(host.ratings==[1300,1100] and guest.ratings==host.ratings and guest.rated,"starting ratings travel through the join code lobby")
	check.call(host.placements==[5,4 if blocked else 5] and guest.placements==host.placements,"lobby agrees on placement counts")
	check.call(guest.code==code and guest.internet.relayed==blocked and host.internet.relayed==blocked
			and attempts==(3 if blocked else 1),"retry an unanswered direct connection before the relay")
	check.call(until(func(): return guest.ping_ms>0 and host.ping_ms==guest.ping_ms),
			"both peers receive the same live ping before Ready")
	var upgrade := blocked and Session.Link.available()
	if upgrade:
		if not check.call(until(func(): return host.path_name()=="Direct P2P" and guest.path_name()=="Direct P2P"),
				"upgrade a live relay to a native ICE data channel"): return
		check.call(until(func(): return guest.link.received>0 and host.server.link.received>0),
				"two-way probes use the upgraded connection")
	guest.toggle_ready()
	check.call(until(func(): return host.ready==2) and not host.world,"internet guest cannot start alone")
	host.toggle_ready()
	if not check.call(until(func(): return host.frame>0 and guest.frame>0),"both Ready start a synchronized internet bout"): return
	if upgrade: interrupt_direct(check)
	# The official decision also applies when priority breaks a tie.
	host.server.ref.rules.score = [11,11]
	host.server.ref.rules.priority = 1
	host.server.ref.rules.winner = 1
	host.server.ref.enter("Final salute",.01,"Salut")
	check.call(until(func(): return host.state=="Finished" and guest.state=="Finished")
			and host.ratings==[1270,1161 if blocked else 1130] and guest.ratings==host.ratings
			and guest.placements==[5,5] and host.placements==guest.placements
			and guest.career.wins==1 and host.career.losses==1,
			"both seats use the referee’s priority winner on the active route")

func interrupt_direct(check: Callable) -> void:
	if not check.call(until(func(): return host.ref.phase=="Fence" and guest.ref.phase=="Fence"),
			"direct connection carries the bout through the opening salute"): return
	var attack := Session.Wire.Command.new()
	attack.move.y = 1.
	attack.aim = Vector2(0.,1.25)
	attack.extension = 1.
	var stand := Session.Wire.Command.new()
	stand.aim = Vector2(-.78,.7)
	var serial := guest.frame
	for i in 48:
		guest.send_input(attack)
		host.send_input(stand)
		tick()
		OS.delay_usec(500)
	check.call(guest.frame>serial and host.server.serial[1]>0 and guest.link.active,
			"direct channel carries poses and guest footwork during fencing")
	guest.link.close()
	if not check.call(until(func(): return host.path_name()=="Relay" and guest.path_name()=="Relay"),
			"loss of direct link returns to relay without leaving"): return
	for i in 1300:
		guest.send_input(attack)
		host.send_input(stand)
		tick()
		if host.ref.phase=="Halt" and guest.ref.phase=="Halt": break
	check.call(host.ref.rules.score==[0,1] and guest.ref.rules.score==host.ref.rules.score
			and guest.ref.rules.lights==[false,true] and host.ref.rules.lights==guest.ref.rules.lights,
			"both fencers receive the same touch after a mid-attack fallback")

func close() -> void:
	host.close()
	guest.close()
	for stream in peers: stream.disconnect_from_host()
	control.stop()
	registrar.close()
	for endpoint in relay: endpoint.close()
