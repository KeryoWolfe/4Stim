# Test plan

The tests a release has to pass (roadmap 1.3), from the instructions'
matrix. Results go in TEST_RESULTS.md, one entry per run.

## How to run them

- **Game:** Fallout 4 1.11.240 (Steam), F4SE 0.7.x, Address Library.
- **Profile:** a separate Mod Organizer 2 profile, saves backed up first.
  At least one run in a small load order: 4Stim, its requirements and the
  test animation pack only (roadmap 3.2).
- **Logs** (each test names the lines to look for):
  - 4Stim: `Documents\My Games\Fallout4\F4SE\4Stim.log`
  - F4SE: `Documents\My Games\Fallout4\F4SE\f4se.log`
  - Papyrus: `Documents\My Games\Fallout4\Logs\Script\Papyrus.0.log`
    (`bEnableLogging=1` under `[Papyrus]` in `Fallout4Custom.ini`)
  - Crashes: the crash logger's folder (Addictol)
- **A test passes** only when what's expected is seen in game *and* in the
  log. No error on screen isn't a pass. Each result is Pass, Fail (with what
  happened and the log lines), Blocked (what stopped it) or Not tested (why).
- `4Stim.log` lines below drop the time and thread (`[12:00:00.000] [1234]`);
  `X` is a form ID, `"…"` a name.

## The matrix

### 1. Installation

| # | Steps | Expected |
|---|---|---|
| 1.1 | Install `4Stim-<version>.zip` with the mod manager, one mod; enable `4Stim.esl`. | Files land under `Data\` (`F4SE\Plugins\4Stim.dll`, `4Stim.ini`, `4Stim\…`, `Interface\`, `Scripts\`, `Sound\fx\4Stim\`, `MCM\Config\4Stim\`). |
| 1.2 | Enable the test pack's and, optionally, the Equip Objects plugin (in the same mod); build the strap-on in BodySlide. | `4StimTestAnims.esp` and `4Stim - Equip Objects.esp` enabled. |
| 1.3 | Uninstall: end any scene, save, remove the mods, load that save. | The save loads; no 4Stim errors in the Papyrus log beyond "unable to bind script" for removed scripts. |

### 2. Dependency checks

| # | Steps | Expected |
|---|---|---|
| 2.1 | Start the game. | `4Stim v…`, `Game version 1.11.240.0, F4SE 0.7.…`, `4Stim loaded`. |
| 2.2 | Without the Address Library (and without Runtime Database). | 4Stim doesn't load and its log or `f4se.log` says why; the game doesn't crash. |
| 2.3 | Without MCM, LooksMenu, FSMP, HHS (one at a time). | The game runs and scenes work; that feature is off (no `Physics: FSMP's DynamicHDT script found`, no morph erections...). |
| 2.4 | Without `4Stim.esl`. | No `API forms: 4Stim.esl found` line; scenes still run, without OStim's factions. |

### 3. Plugin loading

| # | Steps | Expected |
|---|---|---|
| 3.1 | Reach the main menu. | `kPostLoad`, `Papyrus functions bound`, `kGameLoaded`, `HUD menu registered`, `Picker menu registered`; nothing from 4Stim in `f4se.log` but a load. |
| 3.2 | Load a save. | `Preload: scenes, actor properties, expressions and lights read in N ms`; `Scenes: loaded N scene(s) … from N file(s)`. Warnings about single scenes (`no Idle with the editor ID…`) are the pack's, not failures. |

### 4. Papyrus

| # | Steps | Expected |
|---|---|---|
| 4.1 | Compile `4Stim Core\Scripts\Source\User` with the Creation Kit's compiler. | Every script compiles. |
| 4.2 | Load a save and run a scene. | No `FourStim…`/`Four…` errors in `Papyrus.0.log`. |
| 4.3 | An add-on registered for scene events (`FourStim.RegisterForSceneEvents`). | `Scene events: script X registered`; its `FourStim_OnSceneStart` / `End` run. |
| 4.4 | The API example, 4Affinity (`examples/4Affinity`): compile `FourAffinityQuest.psc` against the base scripts and 4Stim's, enable `4Affinity.esp`, load a save with a companion following. | `[4Affinity] ready, watching <companion>` in `Papyrus.0.log`; the MCM page "4Affinity" shows its settings. |
| 4.5 | 4Affinity: MCM **Offer a scene now** (or `cgf "FourAffinityQuest.TestOffer"`), Yes. | A scene with the player and the companion starts (`FourThreadBuilder`); `thread 0 starting`, then `thread 0 started, scene ...` (`4stim_thread_start`). At the end, `thread 0 ended, ... climaxed N times`, N matching the companion's climaxes (`4stim_actor_orgasm`, `4stim_thread_end`, `FourJSON`). Not now: nothing starts. |
| 4.6 | 4Affinity: `setav CA_Affinity 490` on the companion, something they like, then their Admiration talk. | Once the conversation has closed (not during it), "Spend some time together?". Asked once; talking to them again doesn't ask again. |
| 2.32 | Greetings: start a scene with the player next to an NPC who'd greet her (a settler, a shopkeeper). | No greeting during the scene; 4Stim.log "Greetings: off for the scene", then "Greetings: back" after. Out of the scene they greet again. |
| 2.33 | Penis bend: play scenes whose penis and partner didn't line up (the owner's list), with bScenePenisBend=0 (the default). | They line up as in the converter's preview; 4Stim.log "penis bend on (the Align tab's only, and flaccid)", and no "bent N step(s)" lines unless the Align tab set a bend. Non-sexual scenes still go flaccid. |
| 2.30 | A message box during a scene: a Sim Settlements 2 notification (or `cqf` any quest that shows one; or 4Affinity's offer) while in a scene, on a controller and on the keyboard. | A (or E / Enter) dismisses it; 4Stim.log "Scene controls let go for a message box", then "blocked again". After it, jumping, VATS and the Pip-Boy are still blocked in the scene. |
| 2.31 | Jump in a scene, wearing the Gutsy robot backpack with the thruster (or any jetpack). 4Stim.log at the start: "takes off what gives them a jetpack for the scene: ... \"Mr. Gutsy Backpack\"", and the backpack back on after (also with bRedress=0). | Nothing: no thruster, no jump. On a controller, A still works in the HUD (Modern: chooses / shows the HUD again). Out of the scene, jump and the thruster work as before. |
| 4.7 | 4Affinity: their Infatuation talk, passing the romance check. | The scene starts once the conversation has closed (Romance: Start the scene), or asks (Ask). Failing the check, or "maybe later": nothing. |
| 4.8a | 4Affinity: a personal quest. MacCready (or Cait, Curie, Nick) at the affinity talk that starts their quest, then the quest finished. | Nothing after the talk (`... their quest ... is running` in the log); "Spend some time together?" once the quest is completed and the conversation has closed (`personal quest ... completed`). Nick's MS07c and the others must end completed (not just stopped) for this. |
| 4.8b | 4Affinity: sleep with the companion nearby, at `setav CA_Affinity 1000`, then 250, then 0 (several sleeps each). | At 1000, a scene starts about 2 s after every uninterrupted sleep; at 250, about one sleep in four; at 0, never. Each sleep logs `slept, <companion> affinity N = P% chance, rolled R`. Woken early: nothing. Companion too far, or in combat: `can't start now`, nothing. |
| 4.8c | 4Affinity: leaving out. (1) On an offer, **Never with them**. (2) MCM, Companions, with another companion following: switch **Include current companion** off. (3) A modded companion on the vanilla affinity system, as companion. (4) **Include everyone again**. | (1) A notification; `left out: True`; no further offers or sleep scenes with them. (2) The page shows "Current companion: <name>, affinity N (P%)"; off leaves them out, and "Left out:" lists both. (3) Their name and affinity on the page, offers work for them. (4) "Left out: nobody" (reopen the page if it doesn't update), offers again. |
| 4.8d | 4Affinity: the Companions page. Open it; change a companion's affinity (`modav CA_Affinity 100` on them, wait 5 s) and reopen; recruit a modded companion on the vanilla affinity system; switch one companion off; switch Male companions off, then Female companions off. | Female: Piper, Cait, Curie, (Ada); Male: Nick, MacCready, Preston, Hancock, Deacon, Danse, Strong, X6-88, Codsworth, (Longfellow, Gage), each "Name: affinity N (P%)", ", following" for who's with you, the rest "-". The new affinity shows after reopening. The modded companion appears in their list (log: "found a new companion on the affinity system"); a follower without the system logs "... ignored". Off: no offers or sleep scenes with them. Male companions off: the male list hides at once and male companions get nothing; Female off, the reverse. |
| 4.8e | 4Affinity: several companions following at once (a multiple-followers mod). | Each is ", following" on the page; each gets their own threshold offers; after sleeping, each nearby one rolls in turn in the log, the first to pass starts the scene. |
| 4.8f | 4Affinity: Companion Ivy. Her row; talk to her (her count rises, at most one per ~4 game minutes); `set _ivy_Affinity to 99`, then talk once more; her love relationship (PlayerLovesIvy). | Row "Ivy: affinity N/100 (N%)". At 100: "Spend some time together?" once (log "affinity reached 100 on their own system"). Love established: the romance scene (log "romance passed"). An Ivy already past 100 or in love when first read: nothing fires for that. |
| 4.8i | 4Affinity with this 4Stim.dll: two or more companions at 100%, sleep. | 4Stim's picker opens on "Who's in the scene?" with only those companions (log "after sleeping: 4Stim's picker with ..."; 4Stim.log "Picker: opened by a mod"). Tick two, Continue, furniture and scene steps: the scene starts with them, and the Papyrus log says "thread N started from 4Stim's picker with A, B". Close the picker instead: nothing starts. The hotkey's picker afterwards lists everyone near again, and its scenes don't carry "4affinity". |
| 4.8h | 4Affinity: three or more companions at 100%, sleep. Tick two numbers (each toggles [  ] / [X]; Start appears after the first), untick one and tick it again, then Start. | One scene with the player and both picked (log "after sleeping: chose A, B" and "thread N starting with A, B"). With "Affinity reward" set, each companion who climaxed gets it. Picking more than 4Stim has scenes for: "4Stim has no scene for N people. Pick fewer." and the box returns. Clicking a number ticking a different one: tell (the button numbering is assumed to count hidden buttons). |
| 4.8g | 4Affinity: two or more companions following at 100% (`setav CA_Affinity 1000` on each), sleep. Tick one and Start; then sleep again and pick Nobody. | "Who joins you?" with just those companions' names, numbered, in the text, a [  ] N button each, and Nobody; Start appears once one is ticked, and the one ticked starts the scene (log "after sleeping: chose <name>"); Nobody: nothing. Names blank or the wrong companion starting: tell (the box's names come from aliases, the answer from the button's index). |
| 4.8 | 4Affinity: save during its scene, load. | No `[4Affinity]` errors; the next offer works (mod events registered again on load). |

### 5. Actor validation

| # | Steps | Expected |
|---|---|---|
| 5.1 | Press the hotkey looking at nobody, then at a child, a dead NPC, a creature with no scenes. | The picker offers no scene with them; no scene starts. |
| 5.2 | Open the picker near men, women and a futa. | `Actor properties: X has a penis` / `has no penis` match each; clothed men have one. |
| 5.3 | An NPC already in a scene. | They aren't offered for another. |

### 6. Scene startup

| # | Steps | Expected |
|---|---|---|
| 6.1 | Hotkey → pick a partner → Right here → a scene. | `Picker: picked "…"`, `PlaySceneIdles: PlayIdle returned true / true`; both actors in place, facing each other, animating. |
| 6.2 | The same on furniture (a bed, a chair). | `Furniture: X -> (…)`; actors on the furniture. |
| 6.3 | A solo scene, a three-actor scene. | Each actor plays their role. |
| 6.4 | An NPC-only scene (NPC scene hotkey). | It starts and runs in auto mode. |

### 7. Animation

| # | Steps | Expected |
|---|---|---|
| 7.1 | Watch a two-actor scene for a minute. | The actors stay together (no drift): no `Scene guard: … put back` again and again; `Shake watch` shows small numbers. |
| 7.2 | Change speed (`=` / `-`), navigate to other scenes, a transition. | `Player scene: "…" speed N: PlayIdle X ok, X ok`; both change on the same frame. A brief hitch the first time a scene plays is known (DECISIONS.md). |
| 7.3 | Undressing, erection, penis bend, faces, sounds, excitement. | `Undress: X, slots …`, `Erection:`, `Penis bend:`, moans heard, `Excitement:` rises; climax at 100 (`Climax: X (role N)`). |
| 7.4 | A woman in a role that needs a penis (`Intended gender only` off). | `Equip objects: X puts on "ostimstrapon"`; she still reads `has no penis`. |

### 8. Scene completion

| # | Steps | Expected |
|---|---|---|
| 8.1 | Let a scene end on climax (`SetEndOnOrgasm`) and by the HUD's End. | `Scene end: X back to where they stood before the scene`; everyone redressed, normal scale, walking off normally; equip objects off. |
| 8.2 | Talk to the NPC, give them orders, fight. | They respond normally (their AI and packages back). |

### 9. Cancellation

| # | Steps | Expected |
|---|---|---|
| 9.1 | End a scene in its first second. | It ends cleanly, as in 8.1. |
| 9.2 | Hurt a scene actor (`bEndOnDamage`). | The scene ends, as in 8.1. |
| 9.3 | Kill or disable a scene actor (console `disable`). | The scene ends; the others are released. |
| 9.4 | Start a scene, end it, start again ten times. | No actor left frozen, small, undressed or unable to move. |

### 10. Save and load

| # | Steps | Expected |
|---|---|---|
| 10.1 | Save during a scene, load that save (`bResumeScenes=0`). | `Save data: N scene(s) were running in this save`; the actors are released, dressed and free. |
| 10.2 | The same with `bResumeScenes=1`. | `Save data: starting "…"`: the scene starts again. |
| 10.3 | Load another save during a scene; start a new game during one. | Nothing from the old scene carries over. |

### 11. Cell transitions

| # | Steps | Expected |
|---|---|---|
| 11.1 | Start an NPC scene, walk out of the cell or fast-travel. | `Actor 3D: X's 3D was unloaded`; the scene ends or is released; coming back, the NPCs are normal. |
| 11.2 | A scene with a follower, then a load door. | The follower follows normally afterwards. |

### 12. UI and controls

| # | Steps | Expected |
|---|---|---|
| 12.1 | The HUD's tabs: Navigation, Search, Align, Utility (options). | Each opens and acts; `Esc` / `Backspace` hands the keys back. |
| 12.2 | The same with a gamepad. | The d-pad and buttons work as the keys do. |
| 12.3 | Every MCM page; change a setting, export, import. | `MCM: …`; the change takes effect; export / import round-trips. |
| 12.4 | A non-English game language (if a translation is installed). | Texts in that language, English where a text is missing. |
| 12.5 | With F4SE Menu Framework: its menu, 4Stim > Settings; every page; change a switch, a slider, a dropdown; the export button. | `Menu Framework: 14 settings page(s) added` at load; `Menu Framework: <setting> = <value>` for each change, which takes effect (and shows in the MCM); without the framework, `Menu Framework: not installed` and nothing else. |

### 13. Compatibility

| # | Steps | Expected |
|---|---|---|
| 13.1 | With AAF installed, an AAF scene, then a 4Stim scene. | Both work; neither ends the other. |
| 13.2 | In the owner's full load order. | No new crashes; problems compared with the small load order (3.2). |

### 14. Performance

| # | Steps | Expected |
|---|---|---|
| 14.1 | Five minutes of scenes. | No lasting frame drop; `4Stim.log` doesn't grow by more than a few lines a second. |
| 14.2 | Ten minutes after scenes end. | No 4Stim lines still being written; Papyrus log quiet. |

### 15. Packaging

| # | Steps | Expected |
|---|---|---|
| 15.1 | Build the zip (`tools/package.ps1`). | One zip; every file in it is in SOURCE_AUDIT.md's provenance list. |
| 15.2 | Look in the zips. | No Skyrim files (no Skyrim `.pex`, behaviors or `OStim.esp`), no other packs' animations, no Futanari FEV patch. |
| 15.3 | Install from the zips into a clean profile and run 6.1. | Works. |
