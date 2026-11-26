# Blades: design

Date: 2026-11-26
Status: approved in chat, awaiting review of this written spec

## Goal

A game launcher for Linux in the spirit of the 2005 "blades" console dashboard. It shows every
game on the machine (native recomps, PC games, emulator games) as 3D game cases with official
front covers and descriptions, and starts any of them with one button. It works equally as a
desktop window and as a fullscreen, controller-first couch mode (Steam Gaming Mode).

It is a public open-source project (MIT), so it must be safe to publish: see "Public project
rules".

## Public project rules

These apply to everything committed to the repo.

1. **No Microsoft assets or marks.** No Xbox logo, orb or wordmark (including on case art), no
   sounds, fonts, images or code from the original dashboard or from dashboard archives. The UI
   font is an open-licence font (OFL). All colours, meshes, textures and UI sounds are original
   or CC0.
2. **No Microsoft branding in ours.** The project name is "Blades". The README states: unofficial
   fan project, not affiliated with or endorsed by Microsoft. Platform names ("Xbox 360", "PS3",
   "Switch") appear only as plain-text labels that say what a game runs on.
3. **No game content.** Covers and descriptions are downloaded at runtime to each user's own
   cache with their own IGDB credentials. `cache/`, `library.json` and `config.toml` are
   git-ignored. The README credits IGDB as its terms require.
4. **No personal data.** No hard-coded home paths, names or emails. Scan folders are settings
   with generic defaults (`~/Games`, `~/Emulation`, `~/Documents/Apps-Games`); each user's real
   values live only in their local `config.toml`.
5. **Licence:** MIT.

## Tech

- Godot 4.7 (GDScript), run from source with `run.sh`; exported Linux build later.
- Tests: GUT (Godot Unit Test) add-on, vendored under `addons/gut`.
- Runtime data in the project folder by default (`cache/`, `library.json`, `config.toml`),
  overridable with `--data-dir`.

## Components

Each is its own script with a small interface, testable without the UI.

### 1. Library scanner (`scanner/`)

Builds a list of `Game` records from three sources and merges them with the saved library.

`Game` fields: `id` (stable hash of source path), `title`, `platform`, `source_path`,
`launch` (command + args + working dir), `title_id` (optional), `igdb_id` (optional),
`hidden`, `missing`, `play_seconds`, `last_played`, `overrides` (user-edited fields).

Sources:

- **Game folders** (each configured folder, default includes `~/Documents/Apps-Games`): a
  subfolder is a game if it has
  - `recomp.toml`: read `name`, `platform` (`360` → Xbox 360, `ps3` → PS3), `title_id` and
    `launcher` (the script to run); or
  - otherwise a top-level `play.sh`, then `run.sh`, then a single `run-*.sh` (excluding names
    containing `renderdoc`, `debug` or `test`). Platform defaults to "PC & Native".
  - Folders with neither are skipped (tools, libraries, source projects).
  - An optional `blades.toml` in a game folder can set `title`, `platform` or `launch`
    directly.
- **ROM folders** (default `~/Emulation`, scanned recursively): files are matched by extension
  to a system, and the system to an emulator:

  | Extensions | System | Default emulator (flatpak) | Alternatives |
  |---|---|---|---|
  | .nsp .xci .nca | Switch | Eden `dev.eden_emu.eden` | Ryujinx `io.github.ryubing.Ryujinx` |
  | .rvz .wbfs .wad (Wii), .gcm .ciso (GameCube); .iso by folder name | Wii / GameCube | Dolphin `org.DolphinEmu.dolphin-emu` | |
  | .iso .cso under a PSP folder | PSP | PPSSPP `org.ppsspp.PPSSPP` | |
  | .nds | DS | melonDS `net.kuribo64.melonDS` | |
  | other known extensions (.sfc .gba .gb .gbc .n64 .z64 .nes .md .chd) | Retro | RetroArch `org.libretro.RetroArch` with a core chosen per system | |

  `.iso` is ambiguous, so it is decided by the nearest parent folder name (PSP, Wii, GameCube,
  PS2); unknown `.iso` files are listed with platform "Unknown" for the user to fix.
  Folders that hold unpacked dumps (game data, not a playable file) are not games and are skipped
  unless they match a game-folder rule.
  Title is cleaned from the filename: region/revision tags in brackets are removed
  ("Dragon Ball Z - Budokai Tenkaichi 3 (USA) (Rev 1)" → "Dragon Ball Z - Budokai Tenkaichi 3").
- **Manual add**: user picks a script, executable or ROM; title and platform are editable.

Merge rules on rescan: matching is by `id`. User `overrides` always win over scanned values.
Games no longer found are marked `missing` (greyed out), never deleted automatically. Play
time and history are kept.

Emulator commands are templates in `config.toml`, e.g.
`switch = "flatpak run dev.eden_emu.eden -g {path}"`, so users can change them.

### 2. Metadata fetcher (`metadata/`)

- Source: IGDB API v4, authenticated with the user's Twitch client ID and secret (entered in the
  System blade, stored in `config.toml`). Token refreshed automatically.
- Lookup: search by cleaned title, filtered by IGDB platform ID for the game's platform; for
  Xbox 360 games the title ID is stored alongside for later matching. Best match = exact
  normalised title on the right platform, else highest IGDB relevance on that platform.
- Saves to `cache/<game id>/`: `cover.jpg` (IGDB `t_cover_big_2x` or `t_1080p`),
  `meta.json` (`igdb_id`, `name`, `summary`, `first_release_year`, `developer`, `publisher`).
- Runs in a background thread with a queue, rate-limited to IGDB's 4 requests/second. Never
  blocks the UI.
- "Fix match": search IGDB by any text, show results with small covers, user picks one; the
  chosen `igdb_id` is saved as an override and the cache refreshed.
- Missing credentials or no network: the fetcher idles and retries on the next start or when
  credentials are added.

### 3. Game runner (`runner/`)

- Starts the game's launch command with its working directory via `OS.create_process`,
  output redirected to `cache/<game id>/last-run.log`.
- Setting `on_launch`: `hide` (default; the window minimises/hides) or `stay`.
- Watches the process; on exit, restores the launcher, adds the session time to
  `play_seconds`, sets `last_played`, saves the library.
- If the process exits within 5 seconds with a non-zero code, or the command can't start,
  shows an error card with the last 20 lines of `last-run.log`.
- Only one game runs at a time; launching while one is running asks first.

### 4. Dashboard UI (`ui/`)

- **Blades:** tall, semi-transparent panels stacked at the screen edge, each with its name
  written vertically on its tab and its own colour. Order: Recent, Xbox 360, PS3, Switch,
  PC & Native, Retro (Wii, GameCube, PSP, DS, RetroArch systems), System. Platform blades with
  no games are hidden. Switching swings the current blade open like a page turn (about 0.35 s,
  eased).
- **Case row:** each platform blade shows a horizontal row of 3D cases. The selected case is
  larger, turns toward the camera and catches a moving highlight; neighbours sit back at an
  angle.
- **Cases:** one original case mesh (built in Godot or Blender) with per-platform material:
  green for Xbox 360, black for PS3, red for Switch, clear/white for Wii, a neutral dark case
  for PC & Native, a smaller case shape for DS/PSP. Plain spine and header bands only: no
  console logos. The cover texture goes on the front. Games without a cover get a generated
  placeholder showing the title.
- **Details panel:** title, year, developer, the official description (scrollable with the
  right stick), play time, last played.
- **Recent blade:** last 10 games played, across all platforms.
- **System blade:** Rescan, IGDB credentials, scan folders, emulator command per system,
  fullscreen at startup, on-launch behaviour, show hidden games.
- **Options menu (X):** Fix match, edit title/platform/launch command, hide, remove (for
  missing games).
- **Input:** all three work everywhere.

  | Action | Controller | Keyboard | Mouse |
  |---|---|---|---|
  | Previous/next blade | LB / RB | Q / E | click a tab |
  | Move along cases | D-pad / left stick | arrows | wheel / click a case |
  | Play | A | Enter | double-click |
  | Back | B | Esc | right-click |
  | Options | X | Tab | menu button |
  | Scroll description | right stick | PgUp / PgDn | wheel over panel |
  | Fullscreen / window | Start | F11 | |

- **Modes:** starts windowed (1280×720, resizable); `--fullscreen` or the setting starts
  fullscreen. Layout scales to the window size; tested at 1280×720, 1920×1080 and 3840×2160.
- **Sound:** a few short original or CC0 UI sounds (move, blade swing, launch), with a volume
  setting.

## Data files

- `config.toml`: settings and emulator templates (git-ignored; `config.example.toml`
  committed).
- `library.json`: games and their overrides, play time, history (git-ignored). Written
  atomically (temp file + rename) with one `.bak` kept.
- `cache/`: covers, metadata and run logs (git-ignored).

## Error handling

- No network or no IGDB credentials: everything except art works; placeholders shown; art fills
  in later.
- No match or wrong match: placeholder plus "Fix match".
- Game fails to start or exits within 5 s with an error: launcher returns, error card with the
  log tail.
- Emulator not installed (flatpak missing): error card naming the flatpak to install.
- Corrupt `library.json` or `config.toml`: load the `.bak`; if that fails, rescan and start
  fresh, keeping the bad file as `.corrupt` for inspection.
- Missing game files: greyed out, removable from the options menu.

## Testing

- GUT unit tests for: game-folder rules (recomp.toml, script order, exclusions, `blades.toml`),
  ROM extension → system → emulator, `.iso` folder rule, title cleaning, rescan merge (overrides
  win, missing marking, history kept), launch command building from templates, IGDB response
  parsing and best-match choice (from saved sample responses; tests never hit the network),
  play-time accounting, atomic save and corrupt-file recovery.
- Scanner tests build fake game folders in a temp directory, never touching real user files.
- Manual checks: screenshots at 1280×720 windowed and fullscreen; controller, keyboard and
  mouse through every blade; then launching a real recomp, a Switch game and a PSP game.

## Out of scope (for now)

Heroic/Steam/Prism library import, achievements, online features, themes, a media blade,
exported binaries for other OSes.
