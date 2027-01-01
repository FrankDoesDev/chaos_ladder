extends SceneTree
## Writes the license texts every copy of the game has to carry: the engine's, its parts', the fonts'.

func _initialize() -> void:
	var f := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE)
	f.store_string("This game is made with Godot Engine.\n\n" + Engine.get_license_text() + "\n\nPARTS OF THE ENGINE\n")
	for part in Engine.get_copyright_info():
		f.store_string("\n" + part.name + "\n")
		for x in part.parts: f.store_string("  Copyright " + ", ".join(x.copyright) + "\n  License: " + x.license + "\n")
	var texts := Engine.get_license_info()
	for id in texts: f.store_string("\n\n--- " + id + " ---\n\n" + texts[id])
	for name in DirAccess.get_files_at("res://assets/fonts"):
		if name.ends_with(".txt"): f.store_string("\n\n--- Font license, " + name + " ---\n\n" + FileAccess.get_file_as_string("res://assets/fonts/" + name))
	f.close()
	quit()
