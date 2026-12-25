# 4Stim 1.0.0

4Stim is an OStim-style scene framework for Fallout 4: a port of
[OStim NG](https://github.com/VersuchDrei/OStimNG) for Skyrim. You pick
someone (or several people), pick where, and a scene starts; from there you
move between positions on a HUD, or let auto mode run it. It does what OStim
NG does wherever Fallout 4 allows (DECISIONS.md lists where 4Stim differs and
why), with OStim's settings, scene files and Papyrus API, so OStim's scene
packs can be converted and add-ons ported.

## What you need

| | |
|---|---|
| **Required** | Fallout 4 **1.11.240** (Steam), [F4SE](https://f4se.silverlock.org/) for it, Address Library for F4SE Plugins for 1.11.240, a mod manager (Mod Organizer 2 or Vortex) |
| **Experimental** | 1.10.163, 1.10.984 or another 1.11 version, with [Runtime Database](https://www.nexusmods.com/fallout4/mods/108394) instead of the Address Library ("Other game versions") |
| **Recommended** | [Mod Configuration Menu](https://www.nexusmods.com/fallout4/mods/21497) (the settings pages; everything is also in `4Stim.ini`); a crash logger (Addictol) |
| **Optional** | [F4SE Menu Framework](https://www.nexusmods.com/fallout4/mods/105090) (4Stim's settings in its in-game menu, too); A-Body (male) with FO4 Faster HDT-SMP (rigid physics in scenes); [LooksMenu](https://www.nexusmods.com/fallout4/mods/12631) (erections on BodyTalk and Atomic Muscle's `.tri` install); the High Heels System; a skeleton with ZeX's penis bones (penis bend and aim); True Wasteland Body (for the strap-on); [Intiface Central](https://intiface.com/central/) and a toy |

The full list, with what each is for: DEPENDENCY_MATRIX.md. No versions are
required: use the latest of each.

**Use a separate save** (better: a separate mod manager profile). 4Stim
moves NPCs and changes their equipment and AI for the length of a scene.

## Installing

**Remove every older 4Stim first**, and anything of it copied into `Data`
by hand (`F4SE\Plugins\4Stim.dll`, the `F4SE\Plugins\4Stim` folder,
`Scripts\Four*.pex`). An old `4Stim.dll` left behind is the most common
reason the scene key does nothing.

Then install **`4Stim-1.0.0.zip`** with your mod manager, as one mod.
It's an installer: the framework always, and, ticked by default, OStim's
base animations (converted) and the strap-ons and tongues. Enable the
plugins it installs:

1. **`4Stim.esl`**: the framework.
2. **`4StimTestAnims.esp`**: the animations.
3. **`4Stim - Equip Objects.esp`**: strap-ons and tongues (optional: leave it off if you don't want them). Then build **4Stim OStim Strap-On (TWB)** in BodySlide.

Updating: take the new `4Stim.ini`. Settings you changed in the MCM stay.

**Is it loaded?** `Documents\My Games\Fallout4\F4SE\4Stim.log`
starts with `4Stim v1.0.0.0`, `Game version …, F4SE …` and, a few lines on,
`4Stim loaded`.

## Uninstalling

End any scene, save, disable and remove the mod, and load that save.
4Stim keeps nothing in the save that the game needs; the Papyrus log may
mention 4Stim's scripts being missing, which is harmless.

## Playing

| Key | What it does |
|---|---|
| Up arrow | Out of a scene: start one (hold 2 seconds: alone). Aimed at someone in a scene: that scene's options. In a scene: give the HUD the keys, or hand them back. |
| `Shift` + Up arrow | Start a scene between NPCs, even while you're in one. |
| Arrow keys / numpad 8 5 4 6 | Move through the picker and the HUD. |
| Enter / numpad 7 | Choose. |
| Numpad 9 | The HUD: between the list and the tab buttons. |
| Esc, Backspace | Back, or hand the keys back to the game. |
| Numpad + / - | Faster / slower. |
| Numpad 0 | Auto mode on or off. |
| Numpad 1, numpad ., K, L, numpad /, numpad * | Pull out, end the scene, search, Align tab, free camera, hide the HUD (OStim's keys). |

**Controller:** A chooses; with the **4Stim Modern** scheme (default) B goes
to the tab buttons, then hides the HUD. **OStim Classic** (MCM, Controller
page) uses OStim's navigation on the d-pad.

Every setting is on 4Stim's MCM pages and in `F4SE\Plugins\4Stim.ini`;
with F4SE Menu Framework installed, the same pages are also in its menu
under **4Stim > Settings**, taking effect as soon as they're changed.
Settings OStim also has use OStim's names and defaults (docs/SETTINGS.md).

## Add-ons

- **4Affinity**: companions offer a scene when their affinity reaches a new
  level, after a passed romance check, and after sleeping. A separate
  download; an example of what an add-on can do with 4Stim's Papyrus API
  (docs/API.md).
- Scene packs: 4Stim plays OStim NG's scene format. Packs converted for
  Fallout 4 go in as separate mods, with their own plugins.

## Known problems

- **A short hitch the first time a scene plays** (up to about half a second): the game loading the animation. Scenes played before don't hitch.
- **Clipping**: a penis through bodies or faces, hands through bodies, mostly in the animations themselves. Use the Align tab to fix a scene for your characters, and tell us which scenes are worst.
- **First person** in scenes isn't supported yet: scenes switch to third person.
- **Freezes with FO4 Faster HDT-SMP**: its Papyrus functions can stop the game for seconds, more with many SMP actors around. 4Stim's physics swaps call them at scene start and end; A-Body's NPC script calls them all the time.
- **Two SMP plugins at once** (FO4 Faster HDT-SMP and FO4SMP): actors jitter in standing and sitting scenes. Run only one.
- **Toys** only follow scenes you're in (as OStim's), and only actions with a toy slot.
- A wearable penis that isn't on ZeX's penis bones (older mods) can't be aimed by the scene; at large sizes it clips.
- **An NPC who keeps a weapon drawn** doesn't animate (she holds one pose and stutters at each change): 4Stim puts the weapon away three times, then leaves it. Start the scene once they've put it away.

## Other game versions

The same 4Stim runs on 1.10.163, 1.10.984 and other 1.11 versions through
[Runtime Database](https://www.nexusmods.com/fallout4/mods/108394). This is
**experimental** (docs/OLDGEN.md). Tell us on the mod page whether 4Stim loads (the
log lists what it couldn't find, if anything), whether the MCM's texts and
the scene sounds work, and whether scenes start with everyone in place.

## Reporting a problem

Post on the mod page (Bugs tab), with:

1. **What you did and what happened**, step by step, and what you expected.
2. **A screenshot**, if it's something you can see.
3. **The logs, right after it happens** (they're replaced when the game starts):
   - `Documents\My Games\Fallout4\F4SE\4Stim.log`
   - `Documents\My Games\Fallout4\Logs\Script\Papyrus.0.log` (if it isn't there: `bEnableLogging=1` and `bEnableTrace=1` under `[Papyrus]` in `Fallout4Custom.ini`)
   - after a crash, the newest crash log (Addictol, or your crash logger)
4. **Your load order**, or at least your body, physics, animation and AI mods.

## Credits and licence

- **OStim NG** by VersuchDrei and its contributors, which 4Stim ports: its
  design, settings, scene format and data files.
- **OStim NG's base animations**, converted for Fallout 4 and packaged with
  permission (without the vampire and tailjob ones).
- **F4SE** by the F4SE team, **CommonLibF4** and its contributors.
- The testers of the alpha and beta rounds.

4Stim is free software under the **GNU GPL, version 3** (as OStim NG):
`4Stim - LICENSE.txt` in the download. The source is at
<https://github.com/KeryoWolfe/4Stim>.
