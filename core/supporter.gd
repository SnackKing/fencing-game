extends RefCounted
## Offline equipment preferences. Only cache a successful ownership decision.
## No authorization code, browser session or access token is written here.
const Kit = preload("res://core/kit.gd")
const LEGACY_DIGEST := "416125cbe08df04d98ec102ebadb07be517eef4ebea2e8342f2fcd2a5d7d9442"
const LEGACY_SIZE := 99
var directory := "user://"
var unlocked := false
var equipped := Kit.EMPTY.duplicate()

var persisted := false
var pending_kit := {}
var saved_selection := false
var save_failed := false
var notice_pending := false
const NOTICE := "supporter-notice.dat"

func read_bytes(path: String,size: int) -> PackedByteArray:
	var f := FileAccess.open(path,FileAccess.READ)
	if not f or f.get_length()!=size: return PackedByteArray()
	return f.get_buffer(size)

func _has_legacy_unlock() -> bool:
	# Honour existing pre-release profiles. No imports or Downloads access.
	var bytes := read_bytes(directory.path_join("supporter.epee"),LEGACY_SIZE)
	if bytes.is_empty(): return false
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	hash.update(bytes)
	return hash.finish().hex_encode()==LEGACY_DIGEST

func _marker(product_id: int) -> PackedByteArray:
	# The original cache format must survive storefront and title changes.
	return ("Project Epee supporter v2 / %d"%product_id).sha256_buffer()

func restore(product_id: int) -> void:
	var cached := read_bytes(directory.path_join("supporter-v2.dat"),32)
	unlocked = (product_id>0 and cached==_marker(product_id)) or _has_legacy_unlock()
	persisted = unlocked
	notice_pending = unlocked and read_bytes(directory.path_join(NOTICE),1)==PackedByteArray([1])
	_read_kit()

func _read_kit() -> void:
	equipped = Kit.EMPTY.duplicate()
	if unlocked:
		var saved := Kit.decode(read_bytes(directory.path_join("kit-v1.dat"),Kit.BYTES))
		if not saved.is_empty(): equipped = saved

func confirm(product_id: int) -> void:
	if product_id<=0: return
	unlocked = true
	persisted = write_bytes("supporter-v2.dat",_marker(product_id))
	_read_kit()
	saved_selection = not pending_kit.is_empty() and equip(pending_kit)
	save_failed = not pending_kit.is_empty() and not saved_selection
	pending_kit = {}
	notice_pending = true
	if persisted: write_bytes(NOTICE,PackedByteArray([1]))

func acknowledge() -> void:
	if not notice_pending: return
	notice_pending = false
	var path := directory.path_join(NOTICE)
	if FileAccess.file_exists(path): DirAccess.remove_absolute(path)

func write_bytes(filename: String,bytes: PackedByteArray) -> bool:
	var path := directory.path_join(filename)
	var f := FileAccess.open(path+".tmp",FileAccess.WRITE)
	if not f or not f.store_buffer(bytes): return false
	f.close()
	if read_bytes(path+".tmp",bytes.size())!=bytes: return false
	return DirAccess.rename_absolute(path+".tmp",path)==OK

func equip(kit: Dictionary) -> bool:
	if not Kit.valid(kit) or (not unlocked and kit!=Kit.EMPTY): return false
	if not write_bytes("kit-v1.dat",Kit.encode(kit)): return false
	equipped = kit.duplicate()
	return true
