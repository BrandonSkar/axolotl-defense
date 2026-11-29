// Builds the web version into site/axolotl: exports the Godot project with the
// "Web" preset, then Brotli-compresses the engine (.wasm) and the game data
// (.pck). Cloudflare serves files up to 25 MiB and the engine alone is ~38 MB,
// so worker.js sends these pre-compressed copies.
//
// Godot is found at $GODOT, or at the default Windows install path below.
import { execFileSync } from "node:child_process";
import { mkdirSync, readFileSync, readdirSync, rmSync, writeFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";
import { brotliCompressSync, constants } from "node:zlib";

const here = dirname(fileURLToPath(import.meta.url));
const project = join(here, "..");
const out = join(here, "site", "axolotl");
const godot = process.env.GODOT || "C:/Program Files/Godot/Godot_v4.7.1-stable_win64.exe";

rmSync(out, { recursive: true, force: true });
mkdirSync(out, { recursive: true });
execFileSync(godot, ["--headless", "--path", project, "--export-release", "Web", join(out, "index.html")], { stdio: "inherit" });

for (const name of readdirSync(out)) {
  if (!/\.(wasm|pck)$/.test(name)) continue;
  const path = join(out, name);
  const data = readFileSync(path);
  const packed = brotliCompressSync(data, {
    params: { [constants.BROTLI_PARAM_QUALITY]: 11, [constants.BROTLI_PARAM_SIZE_HINT]: data.length },
  });
  writeFileSync(path + ".br", packed);
  rmSync(path);
  console.log(`${name}: ${(data.length / 1e6).toFixed(1)} MB -> ${name}.br ${(packed.length / 1e6).toFixed(1)} MB`);
}
