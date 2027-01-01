extends RefCounted
const DEFAULT_NAME := "Another Unrated fencer"
const Human = preload("res://input/human.gd")
var data := {"hand":0,"coach_hand":0,"auto_roll":1,"grip":0,"sensitivity":1.0,"auto_center":0,"link_hand":int(Human.DEFAULT_LINK_HAND),"sweep_sensitivity":Human.DEFAULT_SWEEP_SENSITIVITY,"sweep_speed":Human.DEFAULT_SWEEP_SPEED,"reverse_wheel":int(OS.get_name()=="macOS"),"stride":0.36,"depth":0.74,"fov":73.0,"ui_size":1,"display":0,"guidance":1,"replays":1,"replay_format":0,"mask":1,"practice_info":0,"reduced":0,"quality":1,"resolution":0,"volume":0.65}
var keys := Human.new().keys
var file := "user://settings.cfg"

var introduced := false
var player_name := DEFAULT_NAME
var follow_basic := true
var current_course := -1
var passed := [{},{}]
var skipped := [{},{}]
var cursor := [0,0]
var bout_count := 0

func read() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(file)!=OK: return
	introduced = cfg.get_value("profile","intro",false)==true
	player_name = str(cfg.get_value("profile","name",DEFAULT_NAME)).strip_edges().left(24)
	if player_name.is_empty(): player_name = DEFAULT_NAME
	follow_basic = cfg.get_value("profile","continue",true)==true
	current_course = clampi(int(cfg.get_value("profile","course",-1)),-1,1)
	bout_count = maxi(0,int(cfg.get_value("profile","bouts",0)))
	for i in 2:
		var section := "course%d"%i
		cursor[i] = maxi(0,int(cfg.get_value(section,"cursor",0)))
		for pair in [["passed",passed],["skipped",skipped]]:
			var stored = cfg.get_value(section,pair[0],{})
			if stored is Dictionary: pair[1][i] = stored
	for k in data:
		var value = cfg.get_value("preferences",k,data[k])
		if typeof(value)==typeof(data[k]): data[k] = value
	for key in data:
		if typeof(data[key])==TYPE_INT:
			data[key] = clampi(data[key],0,2 if key in ["resolution","display","ui_size","replay_format"] else 1)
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

func save() -> bool:
	var cfg := ConfigFile.new()
	cfg.set_value("metadata","bindings_version",2)
	for k in data: cfg.set_value("preferences",k,data[k])
	for k in keys: cfg.set_value("bindings",k,keys[k])
	cfg.set_value("profile","name",player_name)
	cfg.set_value("profile","intro",introduced)
	cfg.set_value("profile","continue",follow_basic)
	cfg.set_value("profile","course",current_course)
	cfg.set_value("profile","bouts",bout_count)
	for i in 2:
		var section := "course%d"%i
		cfg.set_value(section,"cursor",cursor[i])
		cfg.set_value(section,"passed",passed[i])
		cfg.set_value(section,"skipped",skipped[i])
	if cfg.save(file+".tmp")!=OK: return false
	return DirAccess.rename_absolute(file+".tmp",file)==OK
