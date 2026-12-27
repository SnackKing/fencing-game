extends RefCounted
const Human = preload("res://input/human.gd")
var data := {"hand":0,"coach_hand":0,"auto_roll":1,"grip":0,"sensitivity":1.0,"auto_center":0,"link_hand":int(Human.DEFAULT_LINK_HAND),"sweep_sensitivity":Human.DEFAULT_SWEEP_SENSITIVITY,"sweep_speed":Human.DEFAULT_SWEEP_SPEED,"reverse_wheel":int(OS.get_name()=="macOS"),"stride":0.36,"depth":0.74,"fov":73.0,"replays":1,"mask":1,"practice_info":0,"reduced":0,"quality":1,"resolution":0,"volume":0.65}
var keys := Human.new().keys
var file := "user://settings.cfg"

func read() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(file)!=OK: return
	for k in data: data[k] = cfg.get_value("preferences",k,data[k])
	for k in keys: keys[k] = cfg.get_value("bindings",k,keys[k])

	# Older profiles may already use the middle button for another action.
	if not cfg.has_section_key("bindings","center_hand"):
		keys.center_hand = 0
		for candidate in [-MOUSE_BUTTON_MIDDLE,KEY_B,KEY_H,KEY_N,KEY_J,KEY_U]:
			if not keys.values().has(candidate):
				keys.center_hand = candidate
				break
	# Keep a custom H binding from older profiles usable.
	if not cfg.has_section_key("bindings","switch_hand"):
		keys.switch_hand = 0
		for candidate in [KEY_H,KEY_J,KEY_N,KEY_U,KEY_K,KEY_P]:
			if not keys.values().has(candidate):
				keys.switch_hand = candidate
				break

	# Migrate the original default pair together, leaving custom bindings alone.
	if cfg.get_value("metadata","bindings_version",1)<2:
		if keys.hand==KEY_CTRL and keys.quick==KEY_SHIFT:
			keys.hand = KEY_SHIFT
			keys.quick = KEY_CTRL
		if keys.more!=-MOUSE_BUTTON_WHEEL_UP or keys.less!=-MOUSE_BUTTON_WHEEL_DOWN:
			data.reverse_wheel = 0

func save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("metadata","bindings_version",2)
	for k in data: cfg.set_value("preferences",k,data[k])
	for k in keys: cfg.set_value("bindings",k,keys[k])
	cfg.save(file)
