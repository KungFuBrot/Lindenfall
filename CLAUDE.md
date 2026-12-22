# Lindenfall — Mini-JRPG (Godot 4)

Rundenbasiertes Mini-JRPG (früher „RpgGodot“ / „Fable RPG“) im HD-2D-Stil:
Pixelfiguren in düsteren, nebligen 3D-Kulissen mit magischem Licht. Läuft als
Web-Export auf GitHub Pages. Alles entsteht per Code — es gibt nur eine Szene
(`Main.tscn`), keine Editor-Ressourcen. Figuren und Oberflächen werden von
eigenen Werkzeugen gebacken (`tools/figures`, `tools/bake_textures.mjs`).

## Konventionen

- **Spielertexte: Englisch.** Code-Kommentare: Deutsch. Beides beibehalten.
- Typisiertes GDScript (`:=`, `->`), Tabs, LF-Zeilenenden.
- Keine neuen Szenen anlegen. Neue Assets nur aus freien Quellen (CC0,
  CC-BY-SA) unter `assets/<quelle>/` mit eigener `LICENSE.txt` und Eintrag im
  Credits-Bildschirm (`Title.gd`); bei CC-BY-SA jede*n Autor*in namentlich.
- ACHTUNG Grafikstil: Stil-Umbauten nur nach In-Game-Mock und Freigabe
  (mehrere Anläufe wurden abgelehnt, siehe `docs/ki-grafikstil-plan.md`).
  Gewünschte Richtung seit 2026-12: düster, magisch, mystisch. Große Umbauten
  zuerst als Vorher/Nachher-Bilder zeigen (`SHOT` + `tools/compare_shots.gd`).

## Dateikarte — gezielt lesen statt alles laden

| Datei | Inhalt |
|---|---|
| `scripts/Main.gd` | Root: Szenenwechsel Feld/Kampf/Intro/Ende, Input-Map, Fades |
| `scripts/GameState.gd` | **Daten:** Party, Fähigkeiten, Items, ENEMIES (inkl. Boss-Dialoge), XP/Level |
| `scripts/MapData.gd` | **Daten:** Karten (ASCII), Portale, NPC-Dialoge |
| `scripts/Field.gd` | Erkundung: Karte, Bewegung, NPC/Shop, Zufallskämpfe |
| `scripts/Intro.gd` / `Ending.gd` | Story-Texte Anfang/Abspann |
| `scripts/Title.gd` | Titelbild, Menü, Einstellungen, Credits |
| `scripts/DialogBand.gd` | Gesprächsband mit großem Porträt (Feld und Boss-Auftritt) |
| `scripts/hd2d/` | 3D-Kulissen, siehe unten |
| `scripts/AudioManager.gd` | Prozeduraler Chiptune-Synth + Junkala-Tracks |
| `scripts/Fx.gd` | Shader (Figuren, Wasser, Dissolve, Stoßwelle), Oberflächen-Stile |
| `scripts/TouchControls.gd` | Bildschirm-Pad für Mobile |

### Battle-Vererbungskette (`scripts/battle/` + `scripts/Battle.gd`)

Der Kampf ist eine lineare Kette — **eine Klasse darf nur Methoden von sich
selbst oder ihren Vorfahren (weiter oben) aufrufen**, nie nach unten:

| # | Klasse | Inhalt |
|---|---|---|
| 1 | `BattleBase` | Zustand, Konstanten, `_say`, Kleinst-Helfer |
| 2 | `BattleFx` | Generische Effekte: Partikel, Beben, Hit-Stop, Kamera, `_sprint`, Banner |
| 3 | `BattleStage` | Arena-Aufbau, Ambiente, Idle-Animationen |
| 4 | `BattleUi` | Party-/Bossleiste, Menüs, Zielwahl, Input |
| 5 | `BattleBossCine` | Boss-Auftritt, Wut-Phase, Boss-Tod |
| 6 | `BattleDamage` | `_damage_hero` / `_damage_enemy` |
| 7 | `BattleHeroActions` | Helen- & Janosch-Skills |
| 8 | `BattleRaxActions` | Wally: MG, Laser, Raketen, Nuke, Orbital |
| 9 | `BattleSummons` | Ifrit, Leviathan, Bahamut |
| 10 | `BattleEnemyActions` | Gegnerzüge, Boss-AoE/-Ultimates |
| 11 | `Battle` | `_ready`, Rundenschleife, Fähigkeiten-Menü, Sieg/Niederlage, Showcases |

Neue geteilte Helfer gehören nach `BattleFx` (visuell) bzw. `BattleBase` (Zustand).

### Figuren im Kampf

- Jede Kampffigur trägt `Fx.unit_material()` (Meta `unit_mat`): weißer
  Trefferblitz (`_unit_flash`), Kantenlicht in der Arenafarbe, Zielumriss
  (`_set_outline`), Atmen für Gegner mit nur einem Bild. Beim Tod ersetzt der
  Dissolve-Shader das Material.
- `_pose` / `_epose` spielen Schlag-, Zauber-, Treffer- und Angriffsposen
  EINMAL von vorn durch (`POSE_ONCE`, `lock`); der Leerlauf-Ticker hält sich
  solange heraus. Schleifenposen (block, aim, run, cheer) taktet der Ticker.
- Nur schwebende Gegner (`BattleStage.FLOATERS`) und Bosse wippen noch;
  alle anderen stehen (`bob_amp` 0).

### Oberfläche

- `Fx.install_ui_theme()` (Aufruf in `Main._ready`) setzt die Pixelschrift
  DotGothic16 (`assets/fonts`, SIL OFL) und den Fensterrahmen
  `Fx.panel_style()` als Standard für alle Bedienelemente. Lateinische Zeichen
  sind gleich breit — Breiten deshalb in Zeichen rechnen (Schriftgröße / 2 px
  je Zeichen). Ligaturen sind abgeschaltet.
- Gespräche laufen über `DialogBand.say(name, text, porträt, rechts)`; Porträts
  sind die Blätter `face_<id>`. Erste Bestätigung zeigt den Satz ganz
  (`finish`), die zweite blättert.
- Blenden: `Main._wipe(kind, closing, dur)` — 1 Iris (Kartenwechsel),
  2 Rautenraster (Kampf); `_fade` bleibt für Titel/Intro/Abspann.
- Prüfbilder: `MENUSHOT` (Fähigkeiten-Menü), `CREDITSHOT=1` zusammen mit
  `SHOT` (Credits-Tafel).

### 3D-Kulissen (`scripts/hd2d/`)

| Datei | Inhalt |
|---|---|
| `Kit3D` | Baukasten: Materialien, `Builder` (Meshes sammeln), Feuer, Licht, Bannkreise, Sparstufen |
| `Cards` | Runen, Nebel, Falter, Vögel: viele bewegte Karten in einem Zeichenbefehl |
| `Arena3D` | Kampfarenen je Thema (toxic, gold, hate, void); liegt hinter der 2D-Kampfebene |
| `Land3D` | Feld: baut Dorf und Weltkarte aus den ASCII-Karten in `MapData`, Kamera, Schleier |
| `Dungeon3D` | Innenräume für `Land3D` |
| `FieldShaders` | Shader der Feldkulisse; `VEIL` macht alles vor der Heldin durchlässig |
| `Figure3D` | Pixelfigur als aufrechte Karte in der 3D-Welt |
| `NightScene` | Kulisse für Titel, Vorgeschichte und Abspann |

Der Kampf bleibt 2D (Positionen in Bildschirmpixeln), nur die Bühne dahinter ist
3D. Ein Blattpixel ist überall ein Bildschirmpixel; Kameraabstand und Blickwinkel
in `Land3D` hängen daran. Der Renderer ist überall `gl_compatibility`, damit der
Desktop aussieht wie das Web; dort wirken höchstens 12 Punktlichter je Objekt
(Grenzen in `project.godot`).

**Tempo im Web:** Es zählt die Menge der Zeichenbefehle (Dorf rund 130), nicht die
Auflösung: jeder kostet im Browser Prozessorzeit. Deshalb viele gleiche Dinge als
ein MultiMesh (`_scatter`, `Cards`, `Kit3D.halos`), Materialien wiederverwenden;
der `Builder` legt gleiche Oberflächen mit verschiedenen Tönen selbst zusammen.
Läuft es im Web unter 38 Bildern je Sekunde, schaltet `Main._process` die
Sparstufen `Kit3D.thrift` 1 bis 3 hoch (Schatten, Auflösung, Glühen).

### Boss-Mechanik und Schwierigkeit

- Stellschrauben stehen zentral in `GameState.BOSS_TUNING` / `MOB_TUNING`
  (Faktoren auf die Grundwerte in `ENEMIES`). Nie von Hand raten — mit dem
  Bot nachmessen (`AUTOBATTLE`, siehe Befehle).
- Bosse handeln 2× pro Runde (`Battle._run_battle`). `_boss_plan` in
  `BattleEnemyActions` entscheidet: Großangriffe (Flächenangriff, Ultimates)
  werden mit der LETZTEN Aktion einer Runde aufgeladen und mit der ERSTEN der
  nächsten entfesselt — die Helden haben immer eine Runde zum Verteidigen.
- Signaturzüge (`_boss_signature`): Gift (Schlotbaron), MP-Steuer +
  Goldschild in der Wut (Monopolfürst), Mauer des Hasses + Isolation (Spalter),
  Schweigen + zwei Schemen ab 50 % (Die Stille).
- Helden-Status in `h["status"]` (`_add_status`, `_tick_status`,
  `_cure_poison` in `BattleUi`). „Defend" dämpft auf 35 % und gibt MP zurück.
- Gefallene holt nur das Item „Revive" zurück. Nach einer Niederlage geht es
  mit dem Stand von vor dem Kampf weiter (`GameState.snapshot`/`restore`).

### Figuren (`tools/figures/` → `assets/figures/` → `scripts/sprites/Figures.gd`)

Alle Figuren sind eigene 3D-Entwürfe, die ein Node-Skript als Pixelblätter
zeichnet. Nie die PNGs bearbeiten, sondern den Entwurf ändern und neu backen:

- `engine.mjs` Formen, Licht, Farbstufen; `rig.mjs` Skelett und Haltungen;
  `people.mjs` Helden und Dorf; `monsters.mjs` 13 Gegner, 4 Bosse;
  `summons.mjs` Ifrit, Bahamut, Leviathan; `faces.mjs` Porträts.
- `node tools/figures/preview.mjs aus.png 2 4 serena/attack/3 boss/idle/0`
  zeigt einzelne Bilder in Sekunden,
  `node tools/figures/bake.mjs serena boss/idle` backt Blätter und schreibt
  `FigureSheets.gd` (Bildzahlen, Fußlinie, Ankerpunkte). Danach Editor-Lauf,
  damit Godot die Bilder importiert.
- Zugriff im Spiel nur über `Figures.picture / frames / foot / anchor`
  (`anchor(..., "tip")` = Klingen- oder Stabspitze).

Posen: Helden idle/stand/walk/run/attack/attack2/attack3/cast/cast_hold/aim/
block/hit/down/weak/cheer, Gegner idle/attack/hit/down, Bosse zusätzlich roar.
Der Kampf setzt sie über `_pose` (Helden) bzw. `_epose` (Gegner).

`SpriteFactoryLib` → `SpriteFactoryChars` → `SpriteFactory` liefert nur noch
Kleinteile für Effekte (Partikel, Münzen, Finnis Waffen, Requisiten). Aufrufe von
außen laufen über `SpriteFactory.*`.

## Befehle

Godot-Binary (winget, unten kurz `godot`):
`%LOCALAPPDATA%\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\Godot_v4.7-stable_win64_console.exe`
Nach frischem Klon zuerst `--headless --editor --quit`, sonst fehlt `.godot/`.

```powershell
# Skript-/Klassencheck (nach Umbauten immer ausführen):
godot --headless --editor --quit --path .   # Klassen-Cache neu aufbauen
godot --headless --quit --path .            # Spielstart kompiliert alle Skripte

# Runtime-Smoke-Test: spielt alle Kampf-Fähigkeiten automatisch durch
# (headless schlagen nur die save_png-Screenshots fehl — das ist ok):
$env:SPELLSHOT = "$env:TEMP\shots"; godot --headless --path .

# Balancing: Bot spielt jeden Boss im Zeitraffer und druckt Siegquote/Runden.
# Ziel: "smart" 70-90 % Siege, "naive" (nur Angriff) unter 25 %.
# Optional: AUTORUNS=30, AUTOBOT=smart|naive, AUTOLEVEL=-1, AUTOLOG=1 (Protokoll),
# AUTOTUNE="hp=1.6,atk=1.2" (Werte probeweise überschreiben).
$env:AUTOBATTLE = "all"; godot --headless --path .

# Bildtour MIT Fenster (headless kann den Viewport nicht speichern):
# Titel, Intro, alle Karten, Arenen und Bosse -> shots/now/
# (gl_compatibility = derselbe Renderer wie im Web-Build)
$env:SHOT = "$PWD\shots\now"; godot --rendering-method gl_compatibility --path .
# Einzelne Stationen: $env:SHOTONLY = "town,battle_toxic"
# Vorher/Nachher-Montagen gegen shots/baseline/ + Anteil geänderter Pixel:
godot --headless --path . --script tools/compare_shots.gd

# Fertiges Web-Paket prüfen (findet Dateien, die im Export fehlen): aus einem
# LEEREN Ordner starten, sonst springen die Projektdateien ein.
$env:SHOT = "$env:TEMP\pck"; godot --rendering-method gl_compatibility --main-pack <repo>\web\index.pck

# Web-Export (Ziel web/, wird per GitHub Action auf GitHub Pages ausgeliefert):
godot --headless --path . --export-release "Web"
```

## Sitzungsende-Workflow

1. Headless-Check (siehe oben) — muss fehlerfrei sein.
2. Web-Build exportieren.
3. Committen (deutsche Commit-Messages, Muster: `Fix:`/`Feature:`/`Web-Build: … exportiert`).
4. Pushen auf `master` löst den öffentlichen Pages-Deploy aus — bei sichtbaren
   Änderungen erst nach Freigabe der Vorher/Nachher-Bilder.

## Nicht lesen / nicht anfassen

- `web/*` (generierte Binaries — nur per Export erzeugen, nie editieren)
- `.godot/` (Cache), `assets/dtii`, `assets/kenney` (CC0-Packs, fertig)
- `shots/` (Screenshot-Ablage der Debug-Touren, nicht im Repo)
