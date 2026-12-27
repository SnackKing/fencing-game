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
	host.start_internet(1)
	if not check.call(until(func(): return host.state=="Lobby"),"register host before publishing an invitation"): return
	var code := host.code
	check.call(code.begins_with(IDS[0]+".") and not code.contains("test-") and not code.contains(LOOP),
			"share only public ID, room token and check digit")
	guest.join(" "+code+"\n",2)
	if not check.call(until(func(): return guest.state=="Lobby" and host.gear[1]==2),"join internet game by code"): return
	check.call(guest.code==code and guest.internet.relayed==blocked and host.internet.relayed==blocked
			and attempts==(3 if blocked else 1),"retry an unanswered direct connection before the relay")
	check.call(until(func(): return guest.ping_ms>0 and host.ping_ms==guest.ping_ms),
			"both peers receive the same live ping before Ready")
	guest.toggle_ready()
	check.call(until(func(): return host.ready==2) and not host.world,"internet guest cannot start alone")
	host.toggle_ready()
	check.call(until(func(): return host.frame>0 and guest.frame>0),"both Ready start a synchronized internet bout")

func close() -> void:
	host.close()
	guest.close()
	for stream in peers: stream.disconnect_from_host()
	control.stop()
	registrar.close()
	for endpoint in relay: endpoint.close()
