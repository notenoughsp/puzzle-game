extends SceneTree
## Writes THIRD_PARTY.txt: the notices that must ship with a Godot build.


func _init() -> void:
	var out := "Puzzle Game is made with Godot Engine (https://godotengine.org).\n\n" + Engine.get_license_text()
	out += "\n\nComponents used by the engine:\n"
	for c in Engine.get_copyright_info():
		out += "\n" + c.name + "\n"
		for p in c.parts:
			for line in p.copyright:
				out += "  (c) " + line + "\n"
			out += "  License: " + p.license + "\n"
	var texts := Engine.get_license_info()
	for l in texts:
		out += "\n\n--- " + l + " ---\n\n" + texts[l]
	FileAccess.open("res://THIRD_PARTY.txt", FileAccess.WRITE).store_string(out + "\n")
	quit()
