// Baut die Download-Fassung für Windows: node tools/release.mjs alpha-0.5
// Ergebnis: build/Lindenfall-<version>-windows.zip. Braucht die Windows-Vorlage
// von Godot 4.7 (windows_release_x86_64.exe im Ordner export_templates).
import { spawnSync } from "node:child_process";
import { cpSync, mkdirSync, readFileSync, readdirSync, rmSync, statSync, writeFileSync } from "node:fs";
import { join } from "node:path";

const version = process.argv[2];
if (!/^[a-z0-9.-]+$/.test(version ?? "")) throw new Error("Version fehlt, zum Beispiel alpha-0.5");
const root = join(import.meta.dirname, "..");
const godot = process.env.GODOT ?? join(process.env.LOCALAPPDATA, "Microsoft/WinGet/Packages",
	"GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe/Godot_v4.7-stable_win64_console.exe");
const build = join(root, "build");
const game = join(build, "Lindenfall");
const zip = join(build, `Lindenfall-${version}-windows.zip`);

function run(exe, args, env = {}) {
	const r = spawnSync(exe, args, { cwd: root, env: { ...process.env, ...env }, encoding: "utf8" });
	const log = `${r.stdout}${r.stderr}`;
	if (r.status !== 0 || /ERROR/.test(log)) throw new Error(`${exe} ${args.join(" ")}\n${log}`);
}

rmSync(game, { recursive: true, force: true });
rmSync(zip, { force: true });
mkdirSync(join(game, "licenses"), { recursive: true });
writeFileSync(join(build, ".gdignore"), "");

// Dieselbe Nummer in die Eigenschaften der EXE schreiben (alpha-0.5 -> 0.5.0.0).
const digits = [...(version.match(/\d+/g) ?? []), 0, 0, 0, 0].slice(0, 4).join(".");
const presets = join(root, "export_presets.cfg");
writeFileSync(presets, readFileSync(presets, "utf8")
	.replace(/(application\/(?:file|product)_version=)"[^"]*"/g, `$1"${digits}"`));

run(godot, ["--headless", "--path", ".", "--export-release", "Windows"]);
run(godot, ["--headless", "--path", ".", "--script", "tools/engine_license.gd"],
	{ LICENSE_OUT: join(game, "licenses/godot-engine.txt") });
for (const dir of [...readdirSync(join(root, "assets")), "kenney/particles"]) {
	const file = join(root, "assets", dir, "LICENSE.txt");
	if (statSync(file, { throwIfNoEntry: false })) cpSync(file, join(game, "licenses", `${dir.replace("/", "-")}.txt`));
}
writeFileSync(join(game, "README.txt"), `Lindenfall ${version}
A dark, mystical mini JRPG.

Start: unpack the whole folder, then open Lindenfall.exe.
Lindenfall.pck must stay next to it.

Windows may warn about an unknown publisher, because the game is not signed.
"More info" and then "Run anyway" starts it.

Controls
  Arrow keys / WASD   Move, select in menus
  Z / Enter / Space   Confirm, talk, buy
  X / Escape          Cancel, back, skip scene
  Alt+F4              Quit

There is no save game yet: plan about half an hour for the whole story.

Browser version and source: https://github.com/KungFuBrot/Lindenfall
Licenses of all parts are in the "licenses" folder.
`.replaceAll("\n", "\r\n"));

// Das tar von Windows schreibt auch ZIP-Dateien.
run(join(process.env.SystemRoot, "System32/tar.exe"), ["-a", "-c", "-f", zip, "-C", build, "Lindenfall"]);
console.log(`${zip}  ${(statSync(zip).size / 1e6).toFixed(1)} MB`);
