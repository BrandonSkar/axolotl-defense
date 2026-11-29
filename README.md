# Axolotl Defense

A cute underwater army battler made in Godot 4.7. Play it in your browser at
**[brandonskar.com/axolotl](https://brandonskar.com/axolotl/)**.

You're an axolotl commander on an open stretch of sea floor. Your base sits at
the deep end and the enemy's base is up on the shore. Send out axolotl
fighters, slap enemies yourself and break the enemy base before they break
yours. Clear six stages to evolve into the next era (Stone Age, Medieval,
Modern Military and Sci-Fi), each with its own units, enemies and scenery.

- **The battlefield** is open, hilly sand dotted with reef outcrops. Armies
  spread out across the field by their own routes, flow around the reefs and
  fight wherever they meet.
- **Every fighter** has a health bar over its head showing `current / max`
  (green for yours, red for theirs).
- **Between battles** you walk around the lobby, hatch pet eggs (Common to
  Mythic), take on quests and buy permanent upgrades.

## Controls

| Action | Keys |
|---|---|
| Move | WASD or arrow keys (left stick) |
| Jump | Space (A) |
| Turn the camera | Right-drag the mouse, or Q / E (right stick) |
| Zoom | Mouse wheel |
| Slap an enemy | Left-click it (it must be inside the ring around you) |
| Send out a unit | 1, 2, 3 or click its card |
| Upgrade the Worm Farm | F |
| Use (lobby) | E |
| Pause | Esc |

## Project layout

- `scenes/battle/`: the battle (`battle.gd`), units, bases, health bars, the orbit camera and the map
- `scripts/arena.gd`: the battlefield layout (bases, hills, reef outcrops, steering helpers)
- `scripts/game_data.gd`: every tunable number (units, enemies, eras, prices)
- `scripts/save.gd`: the save file (coins, gems, pets, upgrades, quests)
- `scenes/common/`: procedural models, the underwater scenery, UI helpers
- `scenes/menu/`: the walkable lobby
- `shaders/`: toon shading with caustics, sunbeams, sea grass, health bars, the water sky
- `tools/`: headless helpers (`balance_sim.gd` plays a battle with a bot; `screenshot.gd` saves screenshots)
- `web/`: the web build and the Cloudflare Worker that serves it

Everything you see is built from code (procedural meshes and shaders). The only
bundled asset is the [Nunito](https://github.com/googlefonts/nunito) font for the
web build, under the SIL Open Font License (`assets/fonts/OFL.txt`).

## Run it

Open the folder in Godot 4.7 and press Play.

## Web build

The web version uses Godot's Compatibility renderer (WebGL 2), single-threaded,
so it needs no special server headers. Building it needs Godot's web export
templates and Node.js:

```sh
cd web
npm install
npm run build     # exports to web/site/axolotl and Brotli-compresses the big files
npm run dev       # http://localhost:8787/axolotl/
npm run deploy    # builds, then deploys the Cloudflare Worker for brandonskar.com/axolotl
```

`build.mjs` looks for Godot at `$GODOT` (or the default Windows install path).
The engine is about 38 MB, over Cloudflare's 25 MiB limit per file, so the
build stores it Brotli-compressed (about 7 MB) and `worker.js` serves it with
`Content-Encoding: br`.
