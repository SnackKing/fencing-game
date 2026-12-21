extends RefCounted
var data := {"hand":0,"grip":0,"sensitivity":1.0,"stride":0.36,"depth":0.74,"fov":73.0,"mask":1,"reduced":0,"quality":1,"resolution":0,"volume":0.65}
var keys := preload("res://input/human.gd").new().keys
var file := "user://settings.cfg"

func read() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(file)!=OK: return
	for k in data: data[k] = cfg.get_value("preferences",k,data[k])
	for k in keys: keys[k] = cfg.get_value("bindings",k,keys[k])

func save() -> void:
	var cfg := ConfigFile.new()
	for k in data: cfg.set_value("preferences",k,data[k])
	for k in keys: cfg.set_value("bindings",k,keys[k])
	cfg.save(file)
