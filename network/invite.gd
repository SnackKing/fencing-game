extends RefCounted
## An invitation carries the server IPv4 endpoint and a fresh room number.
## Base 32 omits easily confused letters. The final digit catches typos.
const PORT := 28746
const DIGITS := "0123456789ABCDEFGHJKMNPQRSTVWXYZ"

static func addresses() -> PackedStringArray:
	var result := PackedStringArray()
	for ip in IP.get_local_addresses():
		if not valid_ip(ip) or ip.begins_with("127.") or ip.begins_with("169.254."): continue
		if ip.begins_with("192.168.") or ip.begins_with("10."): result.insert(0,ip)
		else: result.append(ip)
	if result.is_empty(): result.append("127.0.0.1")
	return result

static func valid_ip(ip: String) -> bool:
	if not ip.is_valid_ip_address() or ip.contains(":"): return false
	var octets := ip.split(".")
	return octets.size()==4 and int(octets[0])>0 and int(octets[0])<224 and int(octets[3])!=255

static func digits(value: int) -> String:
	var result := ""
	for i in 7:
		result = DIGITS[value&31]+result
		value >>= 5
	return result

static func check(text: String) -> String:
	var total := 7
	for c in text: total = (total*13+DIGITS.find(c))%32
	return DIGITS[total]

static func encode(ip: String,port: int,room: int) -> String:
	if not valid_ip(ip) or port<PORT or port>=PORT+32 or room<=0 or room>0xffffffff: return ""
	var address := 0
	for part in ip.split("."): address = (address<<8)+int(part)
	var raw := digits(address)+DIGITS[port-PORT]+digits(room)
	return "%s-%s-%s-%s"%[raw.left(4),raw.substr(4,4),raw.substr(8,4),raw.substr(12)+check(raw)]

static func valid_id(value: String) -> bool:
	if value.length()!=21: return false
	for c in value:
		if not c in "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_-": return false
	return true

# Only the public rendezvous ID goes into the invitation. The separate
# room value is checked by the fencing server, even after a relay connects.
static func internet(oid: String,room: int,region := 0) -> String:
	if not valid_id(oid) or room<=0 or room>0xffffffff or region<0 or region>=32: return ""
	var raw := oid+"."+digits(room)+(DIGITS[region] if region else "")
	return raw+DIGITS[raw.hash() % 32]

static func decode(code: String) -> Dictionary:
	code = code.strip_edges()
	if code.contains("."):
		if code.length() not in [30,31] or code[21]!=".": return {}
		var oid := code.left(21)
		var token := 0
		for c in code.substr(22,7):
			var digit := DIGITS.find(c)
			if digit<0: return {}
			token = (token<<5)+digit
		var region := DIGITS.find(code[29]) if code.length()==31 else 0
		if internet(oid,token,region)!=code: return {}
		if region: return {"oid":oid,"room":token,"region":region}
		return {"oid":oid,"room":token}
	var raw := code.to_upper().replace(" ","").replace("-","").strip_edges()
	if raw.length()!=16: return {}
	var address := 0
	var room := 0
	for i in 16:
		var digit := DIGITS.find(raw[i])
		if digit<0: return {}
		if i<7: address = (address<<5)+digit
		elif i>7 and i<15: room = (room<<5)+digit
	if check(raw.left(15))!=raw[15] or address>0xffffffff or room==0 or room>0xffffffff: return {}
	var ip := "%d.%d.%d.%d"%[address>>24,(address>>16)&255,(address>>8)&255,address&255]
	if not valid_ip(ip): return {}
	return {"ip":ip,"port":PORT+DIGITS.find(raw[7]),"room":room}
