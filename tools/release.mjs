// Baut die Download-Fassungen: node tools/release.mjs alpha-0.6 [windows|android]
// Ergebnis: build/Lindenfall-<version>-windows.zip und -android.apk. Braucht die
// Vorlagen von Godot 4.7 (windows_release_x86_64.exe und android_release.apk).
//
// Android nimmt nur Updates mit derselben Unterschrift an. Der Schlüssel liegt
// deshalb außerhalb des Repos: ~/keys/lindenfall/key.properties mit storeFile,
// keyAlias und storePassword. Fehlt er, entsteht eine Testfassung (-android-test.apk)
// mit dem allgemeinen Entwicklerschlüssel, die nicht veröffentlicht werden soll.
import { spawnSync } from "node:child_process";
import { cpSync, existsSync, mkdirSync, readFileSync, readdirSync, rmSync, statSync, writeFileSync } from "node:fs";
import { homedir } from "node:os";
import { join } from "node:path";

const version = process.argv[2];
const only = process.argv[3];
if (!/^[a-z0-9.-]+$/.test(version ?? "")) throw new Error("Version fehlt, zum Beispiel alpha-0.6");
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

mkdirSync(build, { recursive: true });
writeFileSync(join(build, ".gdignore"), "");

// Dieselbe Nummer in die Eigenschaften von EXE und App schreiben (alpha-0.5 -> 0.5.0.0).
const digits = [...(version.match(/\d+/g) ?? []), 0, 0, 0, 0].slice(0, 4).map(Number);
const presets = join(root, "export_presets.cfg");
writeFileSync(presets, readFileSync(presets, "utf8")
	.replace(/(application\/(?:file|product)_version=)"[^"]*"/g, `$1"${digits.join(".")}"`)
	.replace(/(version\/name=)"[^"]*"/, `$1"${digits.slice(0, 3).join(".")}"`)
	.replace(/(version\/code=)\d+/, `$1${digits[0] * 10000 + digits[1] * 100 + digits[2]}`));

if (only !== "android") windows();
if (only !== "windows") android();

function android() {
	const file = join(homedir(), "keys/lindenfall/key.properties");
	const own = existsSync(file);
	const key = own ? Object.fromEntries(readFileSync(file, "utf8").split(/\r?\n/).filter((l) => l.includes("="))
		.map((l) => [l.slice(0, l.indexOf("=")).trim(), l.slice(l.indexOf("=") + 1).trim()]))
		: { storeFile: join(process.env.APPDATA, "Godot/keystores/debug.keystore"), keyAlias: "androiddebugkey", storePassword: "android" };
	const apk = join(build, `Lindenfall-${version}-android${own ? "" : "-test"}.apk`);
	rmSync(apk, { force: true });
	run(godot, ["--headless", "--path", ".", "--export-release", "Android", apk], {
		GODOT_ANDROID_KEYSTORE_RELEASE_PATH: key.storeFile,
		GODOT_ANDROID_KEYSTORE_RELEASE_USER: key.keyAlias,
		GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD: key.storePassword,
	});
	rmSync(`${apk}.idsig`, { force: true });
	report(apk);
}

function report(file) {
	console.log(`${file}  ${(statSync(file).size / 1e6).toFixed(1)} MB`);
}

function windows() {
	rmSync(game, { recursive: true, force: true });
	rmSync(zip, { force: true });
	mkdirSync(join(game, "licenses"), { recursive: true });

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
	`.replace(/^\t/gm, "").replaceAll("\n", "\r\n"));

	// Das tar von Windows schreibt auch ZIP-Dateien.
	run(join(process.env.SystemRoot, "System32/tar.exe"), ["-a", "-c", "-f", zip, "-C", build, "Lindenfall"]);
	report(zip);
}
