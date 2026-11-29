# Blades

A game launcher for Linux in the spirit of the classic "blades" console dashboard. Every game on
your PC (native ports, PC games and emulator games) shows up as a 3D game case with its cover and
description, grouped into sliding blades by platform. One button to play. It works as a desktop
window or fullscreen with a controller, and fits nicely into Steam Gaming Mode.

> **Unofficial fan project.** Blades is not affiliated with, endorsed by or sponsored by
> Microsoft. It contains no Microsoft code, artwork, logos, fonts or sounds.

## What it does

- **Finds your games.** Game folders (any subfolder with `play.sh`, `run.sh`, `run-*.sh`,
  `recomp.toml` or `blades.toml`) and ROM folders (Switch, Wii, GameCube, PSP, DS and retro
  systems through RetroArch).
- **Covers and descriptions** from [IGDB](https://www.igdb.com), downloaded on your computer with
  your own free key. Wrong match? Press X → *Fix match*.
- **Plays them.** Starts the game or its emulator, hides while you play, comes back when you
  quit, and keeps play time and a Recent blade.
- **Blades:** Recent · Xbox 360 · PS3 · Switch · PC & Native · Retro · System. Empty ones hide.

## Install

Blades runs on [Godot 4.7](https://godotengine.org) from Flathub:

```bash
flatpak install flathub org.godotengine.Godot
git clone <this repository> Blades
cd Blades
./run.sh               # window
./run.sh --fullscreen  # couch mode
./install-desktop.sh   # optional: add Blades to your app menu
```

`run.sh` lets the sandboxed Godot start games on your system (`flatpak-spawn --host`), so games,
scripts and flatpak emulators all launch normally.

### Steam Gaming Mode

Add `run.sh` as a non-Steam game and set its launch options to `--fullscreen`.

## Covers and descriptions (IGDB keys)

1. Follow IGDB's [getting started](https://api-docs.igdb.com/#getting-started) guide: sign in to
   the Twitch developer console and register an application (it's free).
2. In Blades, open the **System** blade and paste the **Client ID** and **Client secret**.

Keys are saved only in your local `config.toml`, which is never committed.

## Your games

- **Game folders** (System → Game folders; default `~/Documents/Apps-Games` and `~/Games`).
  Each subfolder is one game. Blades looks for, in order: the `launcher` named in
  `recomp.toml`, `play.sh`, `run.sh`, then a single `run-*.sh` (scripts with `debug`, `test` or
  `renderdoc` in the name are skipped). `recomp.toml` can also give the `name`, `platform`
  (`360` or `ps3`) and `title_id`.
- **`blades.toml`** in a game folder sets anything directly:

  ```toml
  title = "My Game"
  platform = "PC & Native"      # or "Xbox 360", "PS3", "Switch", "Retro"
  launch = "./MyGame.AppImage"  # run in the folder by the shell
  ```

- **ROM folders** (default `~/Emulation`): `.nsp .xci` (Switch), `.rvz .wbfs .wad` (Wii),
  `.gcm .ciso` (GameCube), `.nds` (DS), `.sfc .gba .gb .gbc .n64 .z64 .nes .gen .smd` (RetroArch).
  `.iso`/`.cso`/`.chd` are recognised by their folder name (`PSP`, `Wii`, `GameCube`, `PS2`,
  `PS1`); anything else is listed under *Unknown* so you can fix it.
- **Emulators** are commands in System → Emulators, e.g. `flatpak run org.ppsspp.PPSSPP {path}`.
  Switch can use Eden or Ryujinx. RetroArch commands use `{core_dir}` for the cores folder.

Everything you change per game (title, platform, launch command, hidden) is kept across rescans.

## Controls

| Action | Controller | Keyboard | Mouse |
|---|---|---|---|
| Previous / next blade | LB / RB, or D-pad / left stick ← → | Q / E, or ← / → | click a tab |
| Pick a game | D-pad / left stick ↑ ↓ | ↑ / ↓ | wheel, click a game |
| Play | A | Enter | double-click |
| Back / close | B | Esc | click outside |
| Options (fix match, edit, hide) | X | Tab | |
| Scroll description | right stick | PgUp / PgDn | |
| Fullscreen / window | Start | F11 | |

## Files

| File | What it is | Committed? |
|---|---|---|
| `config.toml` | Your settings and IGDB keys | No (see `config.example.toml`) |
| `library.json` | Your games, edits and play time (with a `.bak`) | No |
| `cache/` | Covers, descriptions, last run logs | No |

## Development

```bash
./tests/run.sh                                   # all tests (GUT, headless)
./tests/run.sh -gtest=res://tests/test_library.gd
./run.sh --blade=1 --screenshot=/path/shot.png   # render a screenshot and quit
```

## Credits

- Game data and covers: [IGDB](https://www.igdb.com) (downloaded by each user; none included).
- Font: Signika by The Signika Project Authors (SIL Open Font License).
- Tests: [GUT](https://github.com/bitwes/Gut) (MIT).
- UI sounds, cases and icon: original, made for Blades. See `assets/CREDITS.md`.

## Licence

MIT. See `LICENSE`.
