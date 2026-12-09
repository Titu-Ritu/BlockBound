# BlockBound

A cooperative 2.5D platformer built in Roblox Studio with Luau (about 14,500 lines across 35 scripts).

Players work through ten handcrafted levels. Each level is a compact block room with multiple routes, hidden secrets and gems to collect before the exit unlocks. The final level is a tall catwalk tower. Anyone who enters the same level shares its gems, checkpoints and exit, so co-op happens naturally. Between levels, players spend coins in a gacha-style machine that unlocks collectible character heads.

[![Watch the BlockBound gameplay video](https://img.youtube.com/vi/Sp3KS24z7YI/maxresdefault.jpg)](https://www.youtube.com/watch?v=Sp3KS24z7YI)

*Click the image to watch the gameplay video on YouTube.*

## Features

- **Precision platformer controls:** double jump, wall jump and wall slide, coyote time, jump buffering, variable jump height, ice, bounce pads, one-way platforms, teleporters, and carrying or throwing other players
- **2.5D renderer:** the levels are real 3D blocks seen through a side-on perspective camera, which gives depth, shadows and parallax. A cel-shaded, ink-outlined art style is drawn onto block faces with SurfaceGuis, and characters are flat cut-out puppets. A flat 2D renderer is also available.
- **Shared co-op sessions:** each level runs as one live session with shared objectives, checkpoints and results
- **Collectibles and cosmetics:** a head-reveal machine with rarities, and a closet for equipping unlocked heads
- **Data-driven levels:** levels are defined as rectangle operations on a cell grid and built into tagged parts by an edit-time tool. Player-made levels from the [BlockBound Level Builder](../BlockBound-Level-Builder) load at runtime.
- **Polish:** acid and rising-water hazards, checkpoint and door effects, ambience and sound design, a title screen and a HUD

## Architecture

| Area | Location |
|---|---|
| Server entry point and module wiring | `ServerScriptService/GameServer/Main.server.luau` |
| Level sessions, objectives and checkpoints | `ServerScriptService/GameServer/Sessions.luau` |
| Block behaviour and interactions | `ServerScriptService/GameServer/Blocks.luau`, `Interact.luau` |
| Custom levels from the Level Builder | `ServerScriptService/GameServer/CustomLevels.luau` |
| Level layouts and builder tool | `ServerStorage/LevelTools/` |
| Movement and input (client) | `StarterPlayer/StarterPlayerScripts/PlatformerController.client.luau` |
| 2.5D and 2D renderers | `StarterPlayer/StarterPlayerScripts/Renderer25D.client.luau`, `Renderer2D.client.luau` |
| Shared art style and palette | `ReplicatedStorage/Goober/Style.luau` |

## Repository Structure

The `src/` folder mirrors the game's Explorer hierarchy in Roblox Studio. File suffixes show where each script runs:

| Suffix | Roblox class | Runs on |
|---|---|---|
| `.server.luau` | Script | Server |
| `.client.luau` | LocalScript | Each player's client |
| `.luau` | ModuleScript | Wherever it is required |

When a folder has the same name as a script (for example `Renderer25D/` next to `Renderer25D.client.luau`), it holds that script's child modules.

**Technologies:** Luau, Roblox Studio, DataStoreService, CollectionService, TweenService
