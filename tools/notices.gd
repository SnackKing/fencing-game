extends SceneTree
func _initialize() -> void:
	var f := FileAccess.open("res://build/NOTICES.txt",FileAccess.WRITE)
	f.store_line(Engine.get_license_text())
	for component in Engine.get_copyright_info():
		f.store_line(component.name)
		for part in component.parts:
			f.store_line("\n".join(part.copyright))
			f.store_line(part.license)
	var texts := Engine.get_license_info()
	for key in texts: f.store_line(key+"\n"+texts[key])
	f.store_line("\nFlag artwork · flag-icons 7.3.2\n"+FileAccess.get_file_as_string("res://assets/flags-LICENSE.txt"))
	var addon := "res://addons/webrtc_native/"
	if DirAccess.dir_exists_absolute(addon):
		for file in DirAccess.get_files_at(addon):
			if file.begins_with("LICENSE."):
				f.store_line("\n"+file+"\n"+FileAccess.get_file_as_string(addon+file))
	f.close()
	quit()
