extends SceneTree
## Schreibt Lizenz und Urheber der Godot-Engine in eine Datei (Pflicht bei jeder
## weitergegebenen Fassung). Aufruf über tools/release.mjs, Ziel in LICENSE_OUT.


func _init() -> void:
	var out := FileAccess.open(OS.get_environment("LICENSE_OUT"), FileAccess.WRITE)
	out.store_line("Lindenfall is made with the Godot Engine.\n\n" + Engine.get_license_text())
	out.store_line("\nThird-party parts of the engine\n")
	for part: Dictionary in Engine.get_copyright_info():
		for file: Dictionary in part["parts"]:
			out.store_line("%s: (c) %s; %s" % [part["name"], ", ".join(file["copyright"]), file["license"]])
	var texts := Engine.get_license_info()
	for id: String in texts:
		out.store_line("\n--- %s ---\n\n%s" % [id, texts[id]])
	out.close()
	quit()
