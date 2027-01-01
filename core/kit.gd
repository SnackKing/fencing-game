extends RefCounted
## Appearance only. Keep these indices stable across releases.
const FLAGS = preload("res://core/countries.gd").FLAGS
const MASKS := ["Classic","Glacier","Volt","Ember"]
const GUARDS := ["Silver","Matte black","Shiny gold","Gloss black","Shiny silver","Matte gold"]
const GLOVES := ["Ivory","Carbon","Cobalt","Scarlet","Emerald","Violet","Saffron","Coral","Ice blue","Burgundy","Blush","Teal"]
const LEATHER := ["bbbcba","333945","265acb","cc2c37","16705a","764bbb","f7b632","f46b43","86caff","832644","f097ac","18a5a4"]
const SHOES := ["Club","Tempo","Aero","Pivot","Vector","Tempo Noir","Aero Ice","Pivot Flame","Vector Mint"]
const SOCKS := ["Classic white","Rose","Scarlet","Emerald","Violet","Royal blue","Onyx","Marigold"]
# Transparent leaves the original white knit untouched.
const SOCK_COLORS := [Color.TRANSPARENT,Color("f16699"),Color("cb2037"),Color("079464"),
	Color("843c9e"),Color("2357d6"),Color("222632"),Color("f0a622")]
const EMPTY := {"mask":0,"guard":0,"shoe":0,"glove":0,"sock":0,"surname":"","nation":""}
const SLOTS := ["mask","guard","shoe","glove","sock"]
const BYTES := 41 # four equipment bytes, two lengths, 32 Latin name bytes and three country letters

static func count(slot: String) -> int:
	match slot:
		"mask": return MASKS.size()+FLAGS.size()
		"guard": return GUARDS.size()
		"shoe": return SHOES.size()
		"glove": return GLOVES.size()
		"sock": return SOCKS.size()
	return 0

static func title(slot: String,index: int) -> String:
	match slot:
		"mask": return MASKS[index] if index<MASKS.size() else FLAGS[index-MASKS.size()][1]
		"guard": return GUARDS[index]
		"shoe": return SHOES[index]
		"glove": return GLOVES[index]
		"sock": return SOCKS[index]
	return ""

static func lettering(value: String,code := false) -> String:
	var out := ""
	for ch in value.to_upper():
		var n := ch.unicode_at(0)
		if (n>=65 and n<=90) or (not code and (ch in [" ","-","'","."] or (n>=192 and n<=383 and n!=215 and n!=247))):
			out += ch
			if out.length()>=(3 if code else 16): break
	return out

static func valid(kit: Dictionary) -> bool:
	for slot in SLOTS:
		if typeof(kit.get(slot))!=TYPE_INT or kit[slot]<0 or kit[slot]>=count(slot): return false
	if not kit.get("surname") is String or not kit.get("nation") is String: return false
	return kit.surname==lettering(kit.surname).strip_edges() and kit.nation==lettering(kit.nation,true) and kit.nation.length() in [0,3]

static func encode(kit: Dictionary,with_socks := true) -> PackedByteArray:
	var bytes := PackedByteArray()
	bytes.resize(BYTES)
	if not valid(kit): return bytes
	for i in 4: bytes[i] = kit[SLOTS[i]]
	# Old kit-v1 files have zero in the high nibble, which selects white.
	# Keep the original four IDs intact for peers without the lobby extension.
	if with_socks: bytes[3] |= kit.sock << 4
	var text: PackedByteArray = kit.surname.to_utf8_buffer()
	var team: PackedByteArray = kit.nation.to_ascii_buffer()
	bytes[4] = text.size()
	bytes[5] = team.size()
	for i in text.size(): bytes[6+i] = text[i]
	for i in team.size(): bytes[38+i] = team[i]
	return bytes

static func decode(bytes: PackedByteArray) -> Dictionary:
	if bytes.size()!=BYTES or bytes[4]>32 or bytes[5]>3: return {}
	var kit := EMPTY.duplicate()
	for i in 3: kit[SLOTS[i]] = int(bytes[i])
	kit.glove = bytes[3] & 15
	kit.sock = bytes[3] >> 4
	# Only the Latin ranges supported above can use two-byte sequences.
	var pos := 6
	while pos<6+bytes[4]:
		var b := bytes[pos]
		if b>=128:
			pos += 1
			if b<195 or b>197 or pos>=6+bytes[4] or bytes[pos]<128 or bytes[pos]>191: return {}
		pos += 1
	kit.surname = bytes.slice(6,6+bytes[4]).get_string_from_utf8()
	kit.nation = bytes.slice(38,38+bytes[5]).get_string_from_ascii()
	if not valid(kit) or encode(kit)!=bytes: return {}
	return kit
