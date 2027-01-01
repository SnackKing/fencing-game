extends RefCounted
## Small client for the noray rendezvous protocol. The fencing simulation
## stays on the host. A relay, when needed, forwards the same ENet datagrams.
const Invite = preload("res://network/invite.gd")
const Regions = preload("res://network/regions.gd")
const SERVICE := Regions.DEFAULT
const CONTROL_PORT := 8890
const REGISTER_PORT := 8809
const UNAVAILABLE := "Lobby service unavailable. Retry in a moment or choose LAN if you share a network."
const NO_LOBBY := "Couldn’t join this lobby. Check that it’s still open and copy the code again."
const DIRECT_MS := 2400
var regions := Regions.new()
var region := 0
var choosing := false
var retry_at := 0
var local_path := false
var try_until := 0

var directory := SERVICE
var control_port := CONTROL_PORT
var register_port := REGISTER_PORT
var tcp := StreamPeerTCP.new()
var udp := PacketPeerUDP.new()
var lookup := -1
var directory_ip := ""
var buffer := ""
var error := ""
var target := ""
var oid := ""
var private_id := PackedByteArray()
var local_port := 0
var route_ip := ""
var route_port := 0
var attempt := 0
var relayed := false
var registered := false
var next_registration := 0
var fallback_at := 0
var punch_until := 0
var next_punch := 0
var request_sent := false

func start(other: String) -> void:
	target = other
	if directory==SERVICE:
		if other.is_empty():
			regions.control_port = control_port
			regions.start()
			choosing = true
			return
		if not regions.entries.has(region):
			error = "Unknown lobby region. Check that both games are up to date."
			return
		directory = regions.entries[region]
	resolve_directory()

func resolve_directory() -> void:
	try_until = Time.get_ticks_msec()+3500
	lookup = IP.resolve_hostname_queue_item(directory,IP.TYPE_IPV4)
	if lookup<0: error = UNAVAILABLE

func close() -> void:
	regions.close()
	if lookup>=0:
		IP.erase_resolve_item(lookup)
		lookup = -1
	tcp.disconnect_from_host()
	udp.close()
	private_id.clear()

# A TCP probe can succeed even if that site's UDP registrar is down. Fail
# over only before publishing the invitation. A guest must use its region.
func next_region() -> bool:
	if target or registered: return false
	regions.times.erase(region)
	var next := regions.best()
	if next<0: return false
	close()
	region = next
	directory = regions.entries[next]
	oid = ""
	buffer = ""
	error = ""
	request_sent = false
	next_registration = 0
	resolve_directory()
	return true

func send_line(line: String) -> void:
	if tcp.put_data((line+"\n").to_ascii_buffer())!=OK: error = UNAVAILABLE

func resolve() -> void:
	var status := IP.get_resolve_item_status(lookup)
	if status==IP.RESOLVER_STATUS_WAITING: return
	if status==IP.RESOLVER_STATUS_DONE: directory_ip = IP.get_resolve_item_address(lookup)
	IP.erase_resolve_item(lookup)
	lookup = -1
	if directory_ip.is_empty() or tcp.connect_to_host(directory_ip,control_port)!=OK:
		error = UNAVAILABLE

func request_relay() -> void:
	fallback_at = 0
	retry_at = 0
	relayed = true
	send_line("connect-relay "+target)

func handle(line: String,now: int) -> void:
	var parts := line.split(" ",false,1)
	if parts.size()!=2: return
	var value := parts[1]
	match parts[0]:
		"set-oid":
			if not Invite.valid_id(value) or not oid.is_empty(): error = UNAVAILABLE
			else: oid = value
		"set-pid":
			if not private_id.is_empty() or value.length()>256: return
			private_id = value.to_ascii_buffer()
			if udp.bind(0,"0.0.0.0")!=OK or udp.set_dest_address(directory_ip,register_port)!=OK:
				error = UNAVAILABLE
		"connect","connect-relay":
			if not registered: return
			var via_relay := parts[0]=="connect-relay"
			if target and via_relay!=relayed: return
			var address := directory_ip
			var port := 0
			if via_relay:
				if not value.is_valid_int(): return
				port = int(value)
			else:
				var dest := value.trim_prefix("::ffff:").split(":")
				if dest.size()!=2 or not dest[1].is_valid_int(): return
				address = dest[0]
				if not Invite.valid_ip(address): return
				# A public directory must never direct probes to a local service.
				if directory_ip!="127.0.0.1" and not public_address(address): return
				port = int(dest[1])
			if port<1024 or port>65535: return
			if target and route_ip==address and route_port==port: return
			route_ip = address
			route_port = port
			relayed = via_relay
			attempt += 1
			next_punch = now
			punch_until = now+DIRECT_MS
		"error":
			if target: error = NO_LOBBY

static func public_address(address: String) -> bool:
	var v := address.split(".")
	if v.size()!=4: return false
	var a := int(v[0])
	var b := int(v[1])
	return a not in [0,10,127] and a<224 and not (a==169 and b==254) and not (a==192 and b==168) \
			and not (a==172 and b>=16 and b<=31) and not (a==100 and b>=64 and b<=127)

func register_port_with_service(now: int) -> void:
	if private_id.is_empty() or oid.is_empty(): return
	if now>=next_registration:
		udp.put_packet(private_id)
		next_registration = now+300
	for i in mini(8,udp.get_available_packet_count()):
		var packet := udp.get_packet()
		if udp.get_packet_ip()!=directory_ip or udp.get_packet_port()!=register_port: continue
		if packet!=PackedByteArray([79,75]): continue # ASCII OK
		# Rebind this exact source port for ENet so the NAT mapping survives.
		local_port = udp.get_local_port()
		udp.close()
		registered = true
		next_registration = now+10000
		if target:
			send_line("connect "+target)
			retry_at = now+850
			fallback_at = now+DIRECT_MS
		break

func tick(transport: ENetConnection,paired: bool) -> void:
	if choosing:
		regions.poll()
		if regions.chosen<0: return
		region = regions.chosen
		directory = regions.entries[region]
		choosing = false
		resolve_directory()
		return
	if lookup>=0:
		resolve()
		return
	tcp.poll()
	var status := tcp.get_status()
	if status==StreamPeerTCP.STATUS_CONNECTING: return
	if status!=StreamPeerTCP.STATUS_CONNECTED:
		# An established direct connection is independent of the directory.
		if not paired: error = NO_LOBBY if target and registered else UNAVAILABLE
		return
	if not request_sent:
		tcp.set_no_delay(true)
		send_line("register-host")
		request_sent = true
	var now := Time.get_ticks_msec()
	var count := tcp.get_available_bytes()
	if count>0:
		if count+buffer.length()>4096:
			error = UNAVAILABLE
			return
		buffer += tcp.get_string(count)
		while buffer.contains("\n"):
			var at := buffer.find("\n")
			var line := buffer.left(at).strip_edges()
			buffer = buffer.substr(at+1)
			if not paired: handle(line,now)
			if error: return
	if not registered:
		register_port_with_service(now)
		return
	if paired: return
	if target:
		if retry_at and now>=retry_at:
			send_line("connect "+target)
			retry_at = 0
		if fallback_at and now>=fallback_at: request_relay()
	elif transport:
		if now>=next_registration:
			transport.socket_send(directory_ip,register_port,private_id)
			next_registration = now+10000
	# Both endpoints probe from their actual ENet sockets until connected.
	if transport and now<punch_until and now>=next_punch:
		transport.socket_send(route_ip,route_port,PackedByteArray([0]))
		next_punch = now+80
