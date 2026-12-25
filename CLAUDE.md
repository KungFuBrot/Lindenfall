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
  Gewünschte Richtung seit 2026-12: düster, magisch, mystisch, dazu Anime mit
  asiatischen Gruselelementen (Yokai, Torii, Zauberzettel, Spinnenlilien). Große Umbauten
  zuerst als Vorher/Nachher-Bilder zeigen (`SHOT` + `tools/compare_shots.gd`).

## Dateikarte — gezielt lesen statt alles laden

| Datei | Inhalt |
|---|---|
| `scripts/Main.gd` | Root: Szenenwechsel Feld/Kampf/Intro/Ende, Input-Map, Fades |
| `scripts/dev/` | Prüfwerkzeuge, nur über Umgebungsvariablen: `DevTools` (Bildtour, Szenenfilm, Bot-Serien), `BattleShowcase` (Angriffsfilme), `BattleBot` (spielt Heldenzüge), `StoryBot` (spielt die ganze Geschichte) |
| `scripts/GameState.gd` | **Daten:** Party, Fähigkeiten, Items, ENEMIES (inkl. Boss-Dialoge), XP/Level |
| `scripts/MapData.gd` | **Daten:** Karten (ASCII), Portale, sichtbare Gegner, Truhen, Raststellen |
| `scripts/Field.gd` | Erkundung: Karte, Bewegung, Gespräche, Fragen, Shop, Aufstellung der Gruppe |
| `scripts/chapters/` | Regeln je Kapitel: `Chapter` (Gegner, Truhen, Rast, Gitter), `Smokeworks`, `Spire`, `Fortress`, `Hollow` |
| `scripts/story/Tale.gd` | **Geschichte:** alle Zwischenszenen, Dorfgespräche je Fortschritt, Ziele, Kapitelnamen |
| `scripts/story/Cinema.gd` | Regie für Zwischenszenen: Kulisse, Schauspieler, Kamera, Untertitel, Auswahl |
| `scripts/Ending.gd` | Abspann |
| `scripts/Title.gd` | Titelbild, Menü, Einstellungen, Credits |
| `scripts/DialogBand.gd` | Gesprächsband mit großem Porträt (Feld und Boss-Auftritt) |
| `scripts/hd2d/` | 3D-Kulissen, siehe unten |
| `scripts/AudioManager.gd` | Musik aus Dateien, zwei Synth-Jingles (Sieg, Niederlage), Geräusche mit wechselnden Fassungen |
| `scripts/Fx.gd` | Shader (Figuren, Wasser, Dissolve, Stoßwelle), Oberflächen-Stile, Schriftzeilen |
| `scripts/SpriteFactory.gd` | Kleinteile: weiche Kreise, Verläufe, Vignette, Partikelbilder, drei Requisiten |
| `scripts/TouchControls.gd` | Bildschirm-Pad für Mobile, Antippen von Zeilen (`row_hit`) |

### Battle-Vererbungskette (`scripts/battle/` + `scripts/Battle.gd`)

Der Kampf ist eine lineare Kette — **eine Klasse darf nur Methoden von sich
selbst oder ihren Vorfahren (weiter oben) aufrufen**, nie nach unten:

| # | Klasse | Inhalt |
|---|---|---|
| 1 | `BattleBase` | Zustand, Konstanten, `_say`, Kleinst-Helfer |
| 2 | `BattleFx` | Generische Effekte: Partikel, Beben, Hit-Stop, Kamera, `_sprint`, Banner |
| 3 | `BattleAnime` | Bausteine der Angriffe: Bildphasen, Augen-Einblendung, Fokuslinien, Impact-Bild, Schriftzeichen, Schnitte, Geschosse |
| 4 | `BattleStage` | Arena-Aufbau, Ambiente, Idle-Animationen |
| 5 | `BattleUi` | Party-/Bossleiste, Menüs, Zielwahl, Input |
| 6 | `BattleBossCine` | Boss-Auftritt, Gebrüll, Wut-Phase, Boss-Tod |
| 7 | `BattleDamage` | `_damage_hero` / `_damage_enemy` |
| 8 | `BattleHeroActions` | Helen- & Janosch-Skills |
| 9 | `BattleRaxActions` | Finni: MG, Laser, Raketen, Nuke, Plasmalanze, Orbital |
| 10 | `BattleSummons` | Ifrit, Leviathan, Bahamut |
| 11 | `BattleEnemyActions` | Angriffe der Monster, gemeinsame Bausteine der Gegner |
| 12 | `BattleBossActions` | Bosse: Angriff, Aufladen, Flächenangriff, Signaturzüge |
| 13 | `BattleBossUltimates` | Die acht Ultimates |
| 14 | `Battle` | `_ready`, Rundenschleife, Fähigkeiten-Menü, Gegnerzug mit Boss-Zuglogik, Sieg/Niederlage |

Neue geteilte Helfer gehören nach `BattleFx`/`BattleAnime` (visuell) bzw. `BattleBase` (Zustand).
Vor dem Neubau nachsehen, vieles gibt es schon: `_wait`, `_expire` (später
löschen), `_banner`, `_heat_haze`, `_set_picture` (Bild samt Schatten),
`_alive_enemies`, `_refuse` (Absage im Menü), dazu `Fx.additive()`,
`Fx.material(code, werte)`, `Fx.headline`, `Fx.screen_layer`, `Fx.blink`.

### Aufbau eines Angriffs

Jede Aktion folgt derselben Logik: ansetzen → ausholen → treffen → nachschwingen
→ zurückkehren. Die Phase kommt aus dem Blatt, der Weg aus der Bewegung:

- `_clip(figur, blatt, von, bis, dauer)` spielt einen Bildbereich und bleibt auf
  dem letzten Bild stehen, `_loop` hält eine Schleife, `_rest` gibt an den
  Leerlauf zurück. Treffer, Ton und Beben gehören auf das Trefferbild.
- Bildnummern sind Kommazahlen: zwischen 3 und 4 liegen gebackene Zwischenbilder
  (`sub` in `tools/figures/modules.mjs`). Immer über `_clip`/`_loop`/`Figures.play`
  oder einen Tween laufen lassen, nie Bild für Bild weiterschalten. Schließt ein
  `_clip` an den vorigen an (bis 5, dann ab 6), läuft er nahtlos durch.
- Wechselt das Blatt, blendet `_set_picture` die alte Haltung kurz aus.
- Den Leerlauf treibt `BattleStage._breathe`; wer eine Figur selbst bewegt,
  trägt sein Blatt in `lock` ein (machen `_clip` und `_loop` von allein).
- Nichts mitten im Angriff laden: `BattleStage._fetch_ahead` holt Blätter, Zeichen
  und Klänge vorab (Blende, Menüpausen), `Fx.warm_up` übersetzt die Shader. Neue
  Dateien über `Fx.fetch(pfad)` laden, neue Effekt-Shader in `warm_up` eintragen.
- `_anchor(figur)` ist die echte Klingenspitze, Mündung oder Hand im gezeigten
  Bild, `_feet` die Fußlinie: Geschosse und Strahlen immer dort beginnen lassen.
- Gegnerblätter: attack 0–3 heben, 4–5 ausgeholt, 6 Treffer, 7–8 nachschwingen,
  9–11 zurück; special 0–6 sammeln, 7 entladen, 9–11 zurück.
- Finnis Waffen haben je `_on`, `_fire`/`_charge`, `_off`. MG und Strahlgewehr
  gibt es in acht Neigungen (`gun_aim` Bild k, `gun_fire<k>`, `rifle_fire<k>`);
  `_raise_weapon` wählt die, deren Lauf auf das Ziel zeigt.
- Normale Angriffe laufen ohne Kamerafahrt (Wunsch des Nutzers, 2026-12-22);
  `_cam_to` nur bei Spezialattacken.
- `_cut_in` (Augenband) nur für große Angriffe. Schriftzeichen (`_stamp`) sind
  Bildschmuck hinter den Figuren, nie Spieltext. Sie sind mit dem Pinsel
  gemalt (`assets/glyphs`); neue Zeichen erst mit `tools/bake_glyphs.gd` backen.
- Jede Bewegung hat ihren eigenen Klang (siehe Geräusche), nie „slash" für alles.
- Im Bot-Lauf (`auto_mode`) entfallen Einblendungen und Impact-Bilder.

### Geräusche (`tools/sounds/` → `assets/sfx_own/`)

`synth.mjs` enthält Bausteine (Rauschen, Filter, schwingende Körper, Saiten,
Hall), `bake.mjs` die Baupläne: `name: [Lautheit, Anzahl Fassungen, Plan]`.
`node tools/sounds/bake.mjs katana_cut` backt neu, `--sheet bild.png namen…`
zeigt Spektrogramme (hören kann Claude nicht: senkrechte Striche = Knackser).
Danach Editor-Lauf. `play_sfx(id)` sucht dort zuerst, dann in `assets/sfx`.

### Figuren im Kampf

- Jede Kampffigur trägt `Fx.unit_material()` (Meta `unit_mat`): weißer
  Trefferblitz (`_unit_flash`), Kantenlicht in der Arenafarbe, Zielumriss
  (`_set_outline`), Atmen für Gegner mit nur einem Bild. Beim Tod ersetzt der
  Dissolve-Shader das Material.
- `_pose` / `_epose` spielen Treffer-, Block- und Jubelposen
  EINMAL von vorn durch (`POSE_ONCE`, `lock`); der Leerlauf-Ticker hält sich
  solange heraus. Schleifenposen (block, aim, run, cheer) taktet der Ticker.
- Nur schwebende Gegner (`BattleStage.FLOATERS`) und Bosse wippen noch;
  alle anderen stehen (`bob_amp` 0).

### Oberfläche

- `Fx.install_ui_theme()` (Aufruf in `Main._ready`) setzt die Schrift Lato
  (`assets/fonts`, SIL OFL; Symbole aus DotGothic16) und den Fensterrahmen
  `Fx.panel_style()` als Standard für alle Bedienelemente. Spalten nie mit
  Leerzeichen ausrichten, die Zeichen sind verschieden breit.
- Gespräche laufen über `DialogBand.say(name, text, porträt, rechts)`; Porträts
  sind die Blätter `face_<id>`. Erste Bestätigung zeigt den Satz ganz
  (`finish`), die zweite blättert.
- Blenden: `Main._wipe(kind, closing, dur)` — 1 Iris (Kartenwechsel),
  2 Rautenraster (Kampf); `_fade` bleibt für Titel/Intro/Abspann.
- Prüfbilder: `MENUSHOT` (Fähigkeiten-Menü), `CREDITSHOT=1` zusammen mit
  `SHOT` (Credits-Tafel).

### Handy und Touch (Android-App, Web)

- Jeder Finger hält seinen eigenen Knopf (`_follow_finger`), das Kreuz erlaubt Gleiten.
  Neue Listen über `TouchControls.row_hit` antippbar machen, Tastenhinweise über
  `TouchControls.named` schreiben (dort heißen Z und X dann A und B).
- Im Kampf blendet `fight_mode` Kreuz und "A" aus, sie lägen auf dem Menü: Zeilen und Gegner
  werden angetippt, die Zeilen sind höher, solange die Knöpfe sichtbar sind.
- `Kit3D.adaptive()`: Web und Handy regeln die Bildqualität selbst herunter.
- Android-Zurück wirkt wie "B" und beendet nur auf dem Titelbild (`Main._notification`).
- Kein Emulator auf dem Rechner. Ersatz: `FORCE_TOUCH=1` mit `--resolution 1200x540` und
  Skripten, die `InputEventScreenTouch` schicken; Handy-Zweige testet eine `override.cfg` mit
  `_custom_features="mobile"` neben den aus der APK entpackten Spieldaten (`assets/`).
- App-Symbol und `icon.png` kommen aus `tools/bake_icon.gd` (nach neuem Helen-Porträt neu backen).

### 3D-Kulissen (`scripts/hd2d/`)

| Datei | Inhalt |
|---|---|
| `Kit3D` | Baukasten: Materialien, `Builder` (Meshes sammeln), Feuer, Licht, Bannkreise, Sparstufen |
| `Cards` | Runen, Nebel, Falter, Vögel: viele bewegte Karten in einem Zeichenbefehl |
| `Shrine` | Fernöstliche Teile: Torii, Steinlaterne, Lampions, Götterseil, Jizo, Ziegeldach, Zauberzettel, Spinnweben |
| `Arena3D` | Kampfarenen je Thema (toxic, gold, hate, void); liegt hinter der 2D-Kampfebene |
| `Land3D` | Feld: baut Dorf und Weltkarte aus den ASCII-Karten in `MapData`, Kamera, Schleier |
| `Dungeon3D` | Innenräume für `Land3D` |
| `FieldShaders` | Shader der Feldkulisse; `VEIL` macht alles vor der Heldin durchlässig |
| `Figure3D` | Pixelfigur als aufrechte Karte in der 3D-Welt |
| `NightScene` | Kulisse für Titel und Abspann |

Der Kampf bleibt 2D (Positionen in Bildschirmpixeln), nur die Bühne dahinter ist
3D. Ein Blattpixel ist überall ein Bildschirmpixel; Kameraabstand und Blickwinkel
in `Land3D` hängen daran. Der Renderer ist überall `gl_compatibility`, damit der
Desktop aussieht wie das Web; dort wirken höchstens 12 Punktlichter je Objekt
(Grenzen in `project.godot`).

**Tempo im Web:** Es zählt die Menge der Zeichenbefehle (Dorf rund 130), nicht die
Auflösung: jeder kostet im Browser Prozessorzeit. Deshalb viele gleiche Dinge als
ein MultiMesh (`_scatter`, `Cards`, `Kit3D.halos`), Materialien wiederverwenden;
der `Builder` legt gleiche Oberflächen mit verschiedenen Tönen selbst zusammen;
Leuchtendes über `Kit3D.ember` und im Feld in den gemeinsamen Sammler `Land3D._lit`.
Auf dem schwachen Rechner des Nutzers (Intel UHD 620) bremst vor allem die Zahl
der Bildpunkte. Unter 52 Bildern je Sekunde schaltet `Main._process` im Web die
Sparstufen `Kit3D.LEVELS` hoch: erst 3D-Auflösung, dann Bildzeilen insgesamt
(`_limit_canvas`), Schatten, Glühen; die Stufe wird in den Einstellungen gemerkt.
Unschärfe, Farbstimmung und Randabdunklung laufen in EINEM Durchgang
(`Fx.finish`); jede weitere bildfüllende Lage kostet im Vollbild 2 bis 6 ms.

### Geschichte und Kapitel

Helen und Janosch sind Dämonenjäger, Finni sucht mit ihnen seinen Erbauer Konrad (Vorgabe
des Nutzers, 2026-12-24). Wessen Name vom Baum fällt, vergisst sich selbst; eine Maske
macht ihn zum Dämon, wer beim Namen gerufen wird, kommt zurück. Dahinter steckt Mira,
Helens vergessene Schwester. Alles Weitere im Kopf von `Tale.gd`; die Spielenden sollen
es erst nach und nach erfahren. Kurz halten: ein
Kapitel rund fünf Minuten (Wunsch des Nutzers, 2026-12-23).

- Das Intro (`Tale.intro`, rund 3,5 Minuten) hat drei Akte: `_winter`, `_autumn`, `_hunters_come`;
  jeder lässt sich mit `SCENE` einzeln filmen. Es soll sich Zeit nehmen (Wunsch 2026-12-24) und muss
  zu den Rückblenden passen (gleiche Orte, gleiche Sätze). Der Name des Kindes fällt erst in `naming`.
- Kamera über `c.view(punkt, abstand)` ausrichten; bei Gesprächen auf y 0,4 bis 0,7 zielen, sonst
  verdeckt das Band die Figuren.
- Neue Szene: Funktion `static func name(c: Cinema)` in `Tale`, Aufruf über
  `Main.play_scene`. In ihr nur auf Methoden von `c` warten, dann lässt sie sich
  jederzeit überspringen. `c.card` verdeckt den Aufbau der nächsten Kulisse.
- `Land3D.create(id, true)` ist die verschneite Fassung (Rückblenden).
- Kapitelstand liegt in `GameState.progress[karte]`: nach jedem Kampf wird das
  Feld neu gebaut, `setup()` muss den gemerkten Stand wiederherstellen.
- Es gibt keine Zufallskämpfe. Beute gewöhnlicher Kämpfe: `GameState.FOE_BOUNTY`.
- Nach Änderungen an Karten, Rätseln oder Werten den `StoryBot` laufen lassen.

### Boss-Mechanik und Schwierigkeit

- Stellschrauben stehen zentral in `GameState.BOSS_TUNING` / `MOB_TUNING`
  (Faktoren auf die Grundwerte in `ENEMIES`). Nie von Hand raten — mit dem
  Bot nachmessen (`AUTOBATTLE`, siehe Befehle).
- Bosse handeln 2× pro Runde (`Battle._run_battle`). `Battle._boss_plan`
  entscheidet: Großangriffe (Flächenangriff, Ultimates)
  werden mit der LETZTEN Aktion einer Runde aufgeladen und mit der ERSTEN der
  nächsten entfesselt — die Helden haben immer eine Runde zum Verteidigen.
- Signaturzüge (`_boss_signature`): Gift (Schlotbaron), MP-Steuer +
  Goldschild in der Wut (Monopolfürst), Mauer des Hasses + Isolation (Spalter),
  Schweigen + zwei Schemen ab 50 % (Die Stille).
- Helden-Status in `h["status"]` (`_add_status`, `_tick_status`,
  `_cure_poison` in `BattleUi`). „Defend" dämpft auf 35 % und gibt MP zurück.
- Belohnungen stehen in Tabellen: `Battle.BOSS_REWARD` (Meldungen),
  `GameState.BLESSINGS` (Werte).
- Gefallene holt nur das Item „Revive" zurück. Nach einer Niederlage geht es
  mit dem Stand von vor dem Kampf weiter (`GameState.snapshot`/`restore`).

### Figuren (`tools/figures/` → `assets/figures/` → `scripts/sprites/Figures.gd`)

Alle Figuren sind eigene 3D-Entwürfe, die ein Node-Skript als Pixelblätter
zeichnet. Nie die PNGs bearbeiten, sondern den Entwurf ändern und neu backen:

- `engine.mjs` Formen, Licht, Farbstufen; `rig.mjs` Skelett und Haltungen;
  `head.mjs` Köpfe und Haare; `people.mjs` Haltungen und Blätter aller Menschen, dazu je Figur
  `helen.mjs`, `janosch.mjs`, `finni.mjs`, `village.mjs` (Dorf); `clothes.mjs` Kleidung, Hände,
  Schuhe; `wolf.mjs` Yuki; `foes.mjs` die 13 Gegner, `bosses.mjs` die vier Bosse, `monsters.mjs`
  ihr Antrieb, Farben und Bildmaße; `parts.mjs` Baukasten (Platten, Klauen, Masken, Gewänder);
  `summons.mjs` Ifrit, Bahamut, Leviathan; `faces.mjs` Porträts (`face_`) und
  Augenbänder (`cut_`); `props.mjs` Geschosse und Requisiten (`fx_`).
- `node tools/figures/preview.mjs aus.png 2 4 serena/attack/3 boss/idle/0`
  zeigt einzelne Bilder in Sekunden,
  `node tools/figures/bake.mjs serena boss/idle` backt Blätter und schreibt
  `FigureSheets.gd` (Bildzahlen, Fußlinie, Ankerpunkte). Danach Editor-Lauf,
  damit Godot die Bilder importiert. Alles neu dauert rund 15 Minuten; nach
  einem Abbruch behält `KEEP=<Dateizeit in ms>` die jüngeren Blätter, `FIGOUT`
  (bei Klängen `SFXOUT`) leitet einen Probelauf in einen anderen Ordner.
- Figuren sind seit 2026-12-24 nicht mehr verpixelt (Wunsch des Nutzers): weiche
  Farbverläufe, geglättete Kanten, `res` Bildpunkte je Spielpixel (`detail` in
  `modules.mjs`). `Figures.sheet` verkleinert die Rechengröße, sodass im Spiel alles
  weiter in Spielpixeln zählt. Jedes Bild ist einzeln beschnitten (`at`).
- Köpfe kommen aus `head.mjs`, seit 2026-12-24 wieder klar im Anime-Stil (Wunsch des Nutzers, nachdem
  sie zu realistisch geworden waren): große Augen mit kräftigem Lidstrich und klaren Glanzlichtern,
  kleine Nase, schmales Kinn, feine Mundlinie, Haut in zwei Flächen (`skin`, Licht von vorn:
  `FACE_SUN`), Glanzband im Haar (`gloss`). Form ist nur, was den Umriss prägt, alles andere malt
  `paint` in Schichten. Jede Figur bekommt eigene Maße (`FACE` zeigt alle; `big` steuert, wie stark
  die Augen wachsen, bei alten Männern wenig), nie wieder dasselbe Gesicht. Frisuren: `locks` (flache,
  spitze Strähnen, `th` dünn für anliegendes Haar); glatt gekämmtes Haar ist ein Ellipsoid mit
  `comb` (Linien laufen zum Zopf).
- Helen schaut freundlich und wach, nicht grimmig (Wunsch des Nutzers, 2026-12-24).
- Keine Figuren aus Kugeln und Ellipsoiden (Wunsch des Nutzers, 2026-12-24: „wirken wie aus
  Kugeln zusammengesetzt", aber auch „nicht zu eckig"). Bosse, Gegner und Finni bestehen aus
  Platten (`Body.hull`, Hülle um Eckpunkte), Säulen (`Body.prism`) mit weichen Kanten (`soft`)
  und spitzen Bögen (`curl`): hager, gestaffelt, spitz auslaufend. Was zusammengewachsen wirken
  soll (Schädel), kommt mit `k` in eine Gruppe. Augen als schmale Schlitze, nie als runde
  Leuchtpunkte.
- Menschen tragen Stoff statt Wülste: `Body.cloth` (Bahn um einen Bogen) und `Body.hose` (Hosenbein,
  Rock) haben gelegte Falten mit scharfer Kante und keine Nähte. Fertige Teile in `clothes.mjs`:
  `panel`, `tails` (Mantelschöße), `wide` (Hakama), `sleeve`, `sash`, `band`, `trunk`, `limb`, `shoe`,
  `hand` (Finger; `grip` macht eine Faust um den Schaft). Für sehr kurze Ringe `cone` mit `crisp`
  nehmen, `hose` kippt dort.
- Vor dem Backen neuer Figuren prüfen, ob Krallen, Hörner und Fetzen in den Rahmen passen
  (`CAST` Breite/Höhe, `FLOOR` Platz unter der Fußlinie, vor allem bei `down`).
- Yuki (`wolf.mjs`) ist im Kampf ein eigenes Dictionary `wolf` ohne Zug: teilt Helens
  Lebenspunkte, folgt ihren Posen (`_wolf_pose`), `busy` hält ihn während eigener Aktionen frei.
  Er hat ein echtes Wolfsskelett (Schulterblatt, Ellbogen, Knie, Sprunggelenk) und wilde Züge
  (Wunsch 2026-12-24). `walk` ist der Viertakt-Schritt für Szenen, `lope` der Galopp auf der
  Karte. Bildtempo immer aus dem Lauftempo rechnen, sonst rutschen die Pfoten.
- Janosch: menschlich, vielleicht ein Engel. Nur Andeutungen (Mantelbahnen, Ring hinter
  dem Kopf, einzelne Federn, feiner Lichtring in der Iris), es wird nie aufgelöst. Er
  sieht klar männlich aus (Wunsch des Nutzers, 2026-12-24): kräftiger Kiefer, gerade dicke Brauen,
  schmale Augen ohne Wimpern (`lash` unter 0,35), wilder kurzer Schnitt, ein Mundwinkel höher (`smirk`).
- Stil: erwachsen, nicht niedlich (Wunsch 2026-12-22). Rund fünf Köpfe hoch,
  gedeckte Farben (`tone` in `engine.mjs`). Köpfe werden größer
  gezeichnet und mit `Body.resize` verkleinert (`k` in den Maßen); `ref` ist die
  Rumpfhöhe, für die die Kleidung entworfen ist. Helen führt ein Katana.
- `frame(id, anim, bild)` muss gebrochene Bildnummern vertragen: Tabellen über
  `tab(liste, i)` lesen, nie mit `[i]`.
- Kampfbilder werden 1,3-fach gezeichnet (`BATTLE_ZOOM`), Feldbilder einfach.
- Zugriff im Spiel nur über `Figures.picture / frames / foot / anchor`
  (`anchor(..., "tip")` = Klingen- oder Stabspitze).

Posen: alle Helden idle/stand/walk/run/aim/block/cheer/hit/down/weak, dazu je
Held eigene Blätter für jeden Angriff (Liste in `people.mjs`). Gegner
idle/attack/special/hit/down, Bosse zusätzlich roar.

## Befehle

Godot-Binary (winget, unten kurz `godot`):
`%LOCALAPPDATA%\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\Godot_v4.7-stable_win64_console.exe`
Nach frischem Klon zuerst `--headless --editor --quit`, sonst fehlt `.godot/`.

```powershell
# Skript-/Klassencheck (nach Umbauten immer ausführen):
godot --headless --editor --quit --path .   # Klassen-Cache neu aufbauen
godot --headless --quit --path .            # Spielstart kompiliert alle Skripte

# Angriffe als Bildstreifen filmen (ein Bild je 0,11 s, MIT Fenster), um
# Bewegungsabläufe zu beurteilen. SPELLONLY wählt aus (attack, gun, foe0_special …),
# FOES/FOEMAP andere Gegner und Arena:
$env:SPELLSHOT = "$PWD\shots\film"; $env:SPELLONLY = "gun,laser"; godot --rendering-method gl_compatibility --path .
# Bosse: BOSSKEY=boss..boss4, SPELLONLY=boss_entrance,boss_attack,boss_sig,boss_ult,boss_rage,boss_death
$env:BOSSSHOT = "$PWD\shots\film"; $env:BOSSKEY = "boss2"; godot --rendering-method gl_compatibility --path .

# Balancing: Bot spielt jeden Boss im Zeitraffer und druckt Siegquote/Runden.
# Ziel: "smart" 70-90 % Siege, "naive" (nur Angriff) unter 25 %.
# Optional: AUTORUNS=30, AUTOBOT=smart|naive, AUTOLEVEL=-1, AUTOLOG=1 (Protokoll),
# AUTOTUNE="hp=1.6,atk=1.2" (Werte probeweise überschreiben).
# AUTOPLACE=0..2 stellt eine Plage an eine andere Stelle der Reihenfolge ("place" in BOSS_TUNING).
$env:AUTOBATTLE = "all"; godot --headless --path .

# Ganze Geschichte durchspielen (löst alle Rätsel, druckt Zeit und Stufe je
# Kapitel): quick = Kämpfe sofort gewonnen, smart = echte Kämpfe. PLAYORDER ändert
# die Reihenfolge oder spielt mit einem Namen nur ein Kapitel, PLAYSKIP=1
# überspringt die Szenen. fixed_run.gd spielt immer denselben Zufall: zum Messen der
# Schwierigkeit weglassen und mehrere Läufe je Reihenfolge zählen. Ein einzelnes Kapitel
# taugt dafür nicht, dort ist die Gruppe zu schwach.
$env:AUTOPLAY = "quick"; godot --headless --fixed-fps 60 --path . --script tools/fixed_run.gd
# Zwischenszene als Einzelbilder (intro, _winter, _autumn, _hunters_come, memory mit SCENEID=boss..boss3, fading,
# confession, naming):
$env:SCENE = "intro"; $env:SCENEDIR = "$PWD\shots\szene"; godot --rendering-method gl_compatibility --fixed-fps 15 --path . --script tools/fixed_run.gd

# Bildtour MIT Fenster (headless kann den Viewport nicht speichern):
# Titel, Intro, alle Karten, Arenen und Bosse -> shots/now/
# (gl_compatibility = derselbe Renderer wie im Web-Build)
$env:SHOT = "$PWD\shots\now"; godot --rendering-method gl_compatibility --path .
# Einzelne Stationen: $env:SHOTONLY = "town,battle_toxic"
# Vorher/Nachher-Montagen gegen shots/baseline/ + Anteil geänderter Pixel:
godot --headless --path . --script tools/compare_shots.gd

# Umbau ohne sichtbare Folgen? Mit festem Zufall und Takt sind zwei Läufe Bild
# für Bild gleich: vorher und nachher aufnehmen, Dateien vergleichen (cmp).
# Gilt für SHOT, SPELLSHOT, BOSSSHOT und AUTOBATTLE (mit AUTOLOG=1, AUTOSPEED=1).
godot --rendering-method gl_compatibility --fixed-fps 30 --path . --script tools/fixed_run.gd

# Fertiges Web-Paket prüfen (findet Dateien, die im Export fehlen): aus einem
# LEEREN Ordner starten, sonst springen die Projektdateien ein.
$env:SHOT = "$env:TEMP\pck"; godot --rendering-method gl_compatibility --main-pack <repo>\web\index.pck

# Web-Export (Ziel web/, wird per GitHub Action auf GitHub Pages ausgeliefert):
godot --headless --path . --export-release "Web"

# Download-Fassungen (Windows-ZIP samt Lizenztexten, Android-APK) -> build/. Danach daraus
# starten und mit AUTOPLAY prüfen, dann `gh release create`. Ohne eigenen Schlüssel in
# ~/keys/lindenfall entsteht nur eine Android-Testfassung; Schlüssel nie ins Repo:
node tools/release.mjs alpha-0.6            # nur eine: … alpha-0.6 android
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
