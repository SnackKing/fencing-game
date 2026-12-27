extends RefCounted
## Prefer a shared LAN over a hairpin through a home router. Only an
## invitation holder can verify the discovery reply. Never broadcast the code.
const PORT := 28748
var socket := PacketPeerUDP.new()
var key := PackedByteArray()
var challenge := PackedByteArray()
var until := 0
var next := 0
var crypto := Crypto.new()

func tag(data: PackedByteArray) -> PackedByteArray:
	return crypto.hmac_digest(HashingContext.HASH_SHA256,key,data).slice(0,16)

func open(code: String,host: bool) -> void:
	key = code.to_ascii_buffer()
	if socket.bind(PORT if host else 0,"0.0.0.0")!=OK: return
	if not host:
		socket.set_broadcast_enabled(true)
		challenge = crypto.generate_random_bytes(16)
		until = Time.get_ticks_msec()+700

func close() -> void:
	socket.close()

func local(ip: String) -> bool:
	var parts := ip.split(".")
	if parts.size()!=4: return false
	var a := int(parts[0])
	var b := int(parts[1])
	return ip=="127.0.0.1" or a==10 or (a==172 and b>=16 and b<=31) or (a==192 and b==168)

func poll(listen_port: int) -> Dictionary:
	if not socket.is_bound(): return {}
	var now := Time.get_ticks_msec()
	if not challenge.is_empty():
		if now>until:
			close()
			return {}
		if now>=next:
			next = now+200
			var query := challenge+tag(challenge)
			for ip in ["127.0.0.1","255.255.255.255"]:
				socket.set_dest_address(ip,PORT)
				socket.put_packet(query)
	for i in mini(8,socket.get_available_packet_count()):
		var packet := socket.get_packet()
		var address := socket.get_packet_ip()
		if not local(address): continue
		if challenge.is_empty():
			if packet.size()!=32 or tag(packet.slice(0,16))!=packet.slice(16): continue
			var reply := packet.slice(0,16)
			reply.resize(18)
			reply.encode_u16(16,listen_port)
			socket.set_dest_address(address,socket.get_packet_port())
			socket.put_packet(reply+tag(reply))
		elif packet.size()==34 and packet.slice(0,16)==challenge and packet.slice(18)==tag(packet.slice(0,18)):
			close()
			return {"ip":address,"port":packet.decode_u16(16)}
	return {}
