extends SceneTree
## Startet das Spiel mit festem Zufall. Zusammen mit --fixed-fps sind zwei Läufe
## Bild für Bild gleich: so lässt sich nach einem Umbau beweisen, dass sich
## nichts verändert hat. Bildtour, Filme und Bot-Kämpfe wie sonst über die
## Umgebungsvariablen (siehe CLAUDE.md, "Befehle").

func _initialize() -> void:
	seed(4711)
	root.add_child((load("res://scenes/Main.tscn") as PackedScene).instantiate())
