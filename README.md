# 4Stim

An OStim-style scene framework for **Fallout 4** (1.11.240, "Anniversary Edition"), built as an F4SE plugin. Two actors (or one) share a spot, play paired animations, and move between scenes through an in-scene HUD. Animation authors add content with an Idle-record plugin and a JSON file, with no scripting.

> **Status:** alpha (0.3.0), in private testing. Expect breaking changes. Testers: see [docs/ALPHA.md](docs/ALPHA.md); changes are in [CHANGELOG.md](CHANGELOG.md).

## Features

- **Scenes from JSON:** solo and two-actor scenes, multiple speeds, and navigation links between scenes ([docs/SCENES.md](docs/SCENES.md)).
- **Actions:** scenes say who does what to whom (OStim's action types), and roles only go to actors who fit them ([docs/ACTIONS.md](docs/ACTIONS.md)).
- **Excitement and climax:** actors get excited by what the scene's actions do to them, shown on the HUD's meters, and climax at 100, with climax animations and scene-end rules like OStim's ([docs/EXCITEMENT.md](docs/EXCITEMENT.md)).
- **Auto mode:** scenes move on by themselves, OStim-style: foreplay, intercourse, pull-out, speeding up with excitement ([docs/AUTOMODE.md](docs/AUTOMODE.md)).
- **Undressing:** actors take off what each scene's actions need, one piece at a time or with undressing animations, and dress again afterwards with redress animations; undress or dress anyone in the scene from the HUD ([docs/UNDRESS.md](docs/UNDRESS.md)).
- **Transitions:** short "in-between" animations that play once and move on to their destination by themselves.
- **Sequences:** fixed runs of scenes, each played for a set time, startable from the picker, the HUD or Papyrus.
- **In-scene HUD:** a Scaleform HUD with a navigation list, scene icons (`.dds`), actor and speed meters, and keyboard and gamepad control.
- **Customizable HUD:** themes, a replaceable logo animation, Utility entries, or a complete replacement HUD ([docs/HUD_API.md](docs/HUD_API.md)).
- **Starting a scene, like OStim:** the hotkey lists the NPCs near you (the one you're looking at already picked); add as many as a scene allows, then pick where (right here, or a bed, chair, table... near you), and a fitting idle scene starts. Or browse every scene that fits.
- **Group scenes:** three or more actors, as the scenes allow.
- **Several scenes at once:** start scenes with or without yourself in them ("You: not in it" in the picker), and any number run side by side, each with its own excitement and auto mode. "Running scenes" in the picker, or the hotkey aimed at someone in a scene, lets you watch one (free camera and HUD; "Stop watching" leaves it running), switch its auto mode or end it. An actor is never in two scenes at once. Shift + the hotkey (or `keyNpcSceneStart`) starts an NPC scene even while you're in one.
- **Locked in place, and aligned:** everyone in a scene is held on its spot so nothing can push them off, and the HUD's Align tab moves, turns and scales each actor per scene, saved for next time ([docs/ALIGNMENT.md](docs/ALIGNMENT.md)).
- **Actors and roles:** OStim's actor properties (who can take which role), equip objects and strap-ons, futa, and choosing your role ([docs/ACTORS.md](docs/ACTORS.md)).
- **Actor scaling and heels:** everyone is scaled to the animation's size, and High Heels System heels are handled, as OStim does ([docs/SCALING.md](docs/SCALING.md)).
- **Peaks, events and lights:** slaps and strokes on each thrust, spanks with their sound, stimulation and camera shake, and optional face or crotch lights in the dark, as OStim's ([docs/EVENTS.md](docs/EVENTS.md), [docs/LIGHTS.md](docs/LIGHTS.md)).
- **Faces and voices:** facial expressions and moans / climax sounds, from OStim's expression files and voice sets ([docs/EXPRESSIONS.md](docs/EXPRESSIONS.md), [docs/SOUND.md](docs/SOUND.md)).
- **For other mods:** OStim NG's Papyrus API (threads, thread builder, library, metadata, actors, furniture) under 4Stim's names, scene events, a C++ plugin interface for F4SE plugins, and OStim's sex toy support for device plugins ([docs/API.md](docs/API.md)).
- **OStim's settings:** `4Stim.ini` uses OStim NG's setting names and defaults, so Skyrim users can find their way ([docs/SETTINGS.md](docs/SETTINGS.md)).
- **Saving mid-scene:** scenes running when you save end cleanly when that save is loaded, as in OStim, or start again with `bResumeScenes=1`.
- **Free camera** during scenes, with the player's controls locked to what a scene allows.
- **Scene events for other mods:** start, change, speed change and end, delivered to Papyrus.

Children are never eligible for scenes.

## Requirements (players)

- Fallout 4 **1.11.240**
- [F4SE](https://f4se.silverlock.org/) for that runtime
- Address Library for F4SE Plugins, for that runtime
- Other versions (1.10.163, 1.10.984, other 1.11.x) are experimental, with [Runtime Database](https://www.nexusmods.com/fallout4/mods/108394) instead of the Address Library (CommonLibF4RD's resolver is built in): see [docs/OLDGEN.md](docs/OLDGEN.md)
- `4Stim.esl` enabled (in `Data\`; a light plugin): OStim's API factions, form lists and keywords for add-ons (docs/API.md). 4Stim runs without it, without those.
- An animation pack with scene files. The test pack is OStim NG's own scene files (under OStim's ids) playing animations converted for Fallout 4; this repository has only its additions file, `Data\F4SE\Plugins\4Stim\Scenes\4StimTestAnims.json` (redress scenes, undress steps, test sequences). Its `4StimTestAnims.esp`, animations and OStim's scene files aren't in this repository.

## Usage

| Key | Action |
|---|---|
| Up arrow (the hotkey) | Out of a scene: start one (who, where, then a scene; held 2 seconds: alone). In a scene: give the HUD the arrow keys / d-pad, or hand them back. |
| `Shift` + Up arrow | A scene between NPCs |
| Arrow keys / numpad 8 5 4 6, d-pad | Move through the picker and the HUD |
| Enter / numpad 7 / A | Choose |
| Esc or Backspace / B | Back, or hand the keys back to the game |
| Numpad + / - | Scene speed up / down |
| Numpad 0 | Auto mode on / off |

Every key is set in `Data\F4SE\Plugins\4Stim.ini` or on the MCM's Controls page (OStim's keys and names). Testers: docs/BETA.md.

## Project documents

| Document | What's in it |
|---|---|
| [ARCHITECTURE.md](ARCHITECTURE.md) | How the plugin, scripts and HUD fit together; a scene from start to end |
| [DECISIONS.md](DECISIONS.md) | Where 4Stim departs from OStim, and why |
| [SOURCE_AUDIT.md](SOURCE_AUDIT.md) | What 4Stim took from OStim NG, and where every borrowed file comes from |
| [DEPENDENCY_MATRIX.md](DEPENDENCY_MATRIX.md) | What 4Stim needs and works with, and the libraries built in |
| [PORTING_STATUS.md](PORTING_STATUS.md) | Each feature: tested, built but untested, or open |
| [TEST_PLAN.md](TEST_PLAN.md) / [TEST_RESULTS.md](TEST_RESULTS.md) | The tests a release has to pass, and the runs so far |
| [CHANGELOG.md](CHANGELOG.md) | Changes by version |
| [docs/PORTING_ROADMAP.md](docs/PORTING_ROADMAP.md), [docs/TODO.md](docs/TODO.md) | The plan, and what's left |

## Repository layout

```
src/                   F4SE plugin (C++23, CommonLibF4)
Data/                  Files that ship with the mod
  F4SE/Plugins/        4Stim.ini, scene, action, furniture and physics files
  Interface/4Stim/     HUD themes
  Scripts/Source/User/ Papyrus sources (FourStim, FourStimScene, FourStimMenu, FourStimTest)
Interface-src/         ActionScript 3 sources for the picker and HUD movies
tools/                 package.ps1 (test build archives)
docs/                  Scene format (SCENES.md), HUD API (HUD_API.md), API for other mods (API.md)
include/4Stim/         C++ plugin interface for other F4SE plugins (PluginInterface.h)
lib/commonlibf4/       CommonLibF4, Dear Modding's fork (git submodule, pinned)
```

## Building

### Plugin (DLL)

Requirements: [XMake](https://xmake.io) 3.0+ and a C++23 compiler (MSVC or Clang-CL).

```bat
git clone --recurse-submodules https://github.com/KeryoWolfe/4Stim
cd 4Stim
xmake build
```

After that, `build.bat` in the repository's root does it all: `git pull`, the submodules, then `xmake build -r` (`build.bat quick` builds only what changed, `build.bat nopull` skips the pull); the window stays open with the result.

The DLL lands in `build\windows\`. To have it copied straight into a mod manager or game folder, set `XSE_FO4_MODS_PATH` or `XSE_FO4_GAME_PATH` first. For Visual Studio, run `xmake project -k vsxmake`; for clangd, run `xmake project -k compile_commands`.

### Interface movies (SWF)

Requirements: the [Apache Flex SDK](https://flex.apache.org/) (playerglobal 11.0) and Java.

Set `FLEX_HOME` at the top of `Interface-src\build.bat`, then run it. The movies are written to `Interface-src\out\Interface\`; copy that folder into `Data\`.

### Papyrus

Compile the scripts in `Data\Scripts\Source\User\` with the Creation Kit's Papyrus compiler.

### Test builds

`tools\package.ps1` packages a test build: `4Stim-<version>.zip` (now 1.0.0; `-Stage beta` / `alpha` for a test build), a FOMOD installer (the framework always; the test pack and the Equip Objects add-on ticked by default; `-NoFomod` for the old single mod; 4Affinity gets its own archive, uploaded as a separate add-on), with the testers' read-me (docs/BETA.md), in `release\`. `-Stage alpha` makes alpha archives with docs/ALPHA.md. Build the plugin, movies and scripts first. The top of the script says where it takes each file from; it stops if one is missing or if anything SOURCE_AUDIT.md keeps out of packages is in one (vampire and tailjob animations are left out of the test pack), and warns about anything older than its source:

```bat
powershell -ExecutionPolicy Bypass -File tools\package.ps1
```

## Credits

- [OStim NG](https://github.com/VersuchDrei/OStimNG) for the design this framework follows, the action types (`Actions\Default.json`) and the scene data used for testing
- [CommonLibF4](https://github.com/libxse/commonlibf4), [Dear Modding's fork of it](https://github.com/Dear-Modding-FO4/commonlibf4) (which 4Stim builds against), and the [F4SE](https://f4se.silverlock.org/) team

## License

GPL-3.0 with the modding exception in [EXCEPTIONS](EXCEPTIONS). See [LICENSE](LICENSE).
