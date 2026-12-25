# Test results

Every recorded run (roadmap 1.4), newest first, in the instructions'
format. Test numbers refer to TEST_PLAN.md; roadmap numbers to
docs/PORTING_ROADMAP.md. A result is Pass only when it was seen in game and
in the log.

## Setup (all runs below unless a run says otherwise)

| | |
|---|---|
| Game | Fallout 4 1.11.240.0 (Steam) |
| F4SE | 0.7.9.0 |
| 4Stim | `4Stim v0.5.0.0` (development builds from `main`, built by the owner with `xmake build -r`) |
| Load order | The owner's: Mod Organizer 2, profile "4Stim Testing", a large load order (not a clean install). No small-load-order run yet (test 13.2, roadmap 3.2). |
| Animations | The test pack (OStim's base animations, converted) and other converted packs (test material) |
| Logs | `4Stim.log`, `Papyrus.0.log`, Addictol crash logs, read by Claude from the owner's computer |

## Coverage of TEST_PLAN.md

| Area | Status |
|---|---|
| 1. Installation | Not tested as a whole: development builds are copied into a mod folder, not installed from zips (15.3 covers it at beta) |
| 2. Dependency checks | Not tested: needs the small load order |
| 3. Plugin loading | Pass (every run: `4Stim loaded`, `Papyrus functions bound`, `Scenes: loaded 724 scene(s)…`) |
| 4. Papyrus | Pass for 4.1 and 4.3 (owner compiles every change; an add-on's scene events registered, 10 November); 4.2 Pass in the runs below |
| 5. Actor validation | 5.2 Pass (12 November); 5.1, 5.3 Not tested |
| 6. Scene startup | 6.1, 6.2 Pass; 6.3, 6.4 Not recorded in this format |
| 7. Animation | 7.1 Pass (7 November, 2.3); 7.2 Pass with the known first-play hitch; 7.3 Pass; 7.4 Pass (12 November) |
| 8. Scene completion | 8.1 Pass (`Scene end: X back to where they stood before the scene`, every run); 8.2 Not tested |
| 9. Cancellation | Not tested in this format |
| 10. Save and load | Not tested in this format |
| 11. Cell transitions | Not tested |
| 12. UI and controls | 12.1, 12.3 Pass (used in every run); 12.2, 12.4 Not tested |
| 13. Compatibility | Not tested |
| 14. Performance | 14.1 measured for scene changes only (12 November) |
| 15. Packaging | Not tested (beta) |

## Runs

### 24 November 2026: owner, player hold (`bHoldPlayer`)

| | |
|---|---|
| Setup | 4Stim with `bHoldPlayer=1` (commit 9ad36dc). |
| Steps | A scene with the player; Down / up and other moves in the Align tab. |
| Expected | No vibration at any height; the player doesn't sink. |
| Actual | No vibration while moving her around in the Align tab; none on scene changes; after the scene she walks normally (owner). |
| Status | **Pass** (the tester's report of 22 November). |

### 20 November 2026: owner, 1.10.163 (GOG), player sinking on a sleeping bag

| | |
|---|---|
| Setup | As 19 November (1.10.163), with `bNoActorCollision` back; the Align tab change. |
| Steps | Standing scenes with an NPC (2206388E) on a sleeping bag (22063827); again on another sleeping bag (22063883). |
| Expected | Both actors stay on their spots; the Align tab takes Left / Right only after Yes. |
| Actual | Jitter gone. Align tab works as intended (owner). On the first bag the player sank slowly into the ground during Standing Apart (to the knees in the video); nothing in the log (the lock's watchdog leaves the player alone); not on the second bag. |
| Status | Jitter, Align: **Pass**. Sinking: **Fail**, fixed in code (no-collision for NPCs only), to be retested. |
| Retest (same night) | No sinking. A faint vibration of the player stayed. `bCollisionWatch=1`: her held position and drawn root 0.00 off her spot, every 2 s window. FO4SMP V1.1's log: the player's TWB breast bones exploded when the scene moved her onto the spot and were reset, 3-13 bad simulated poses rejected a minute and 1-5 rest-pose resets a minute after that. **Most likely not 4Stim**: the player's SMP breast and belly physics (FO4SMP, the owner's port); to confirm with FO4SMP's physics off for the player. |
| Then | Not FO4SMP (off: still there), not head tracking, not upscaling, frame generation, ActorVelocityFramework or HighFPSPhysicsFix, not OG (AE too); not in NPC-only scenes; only on sleeping bags. -3 down in the Align tab stopped it: the spot was 16 above the bag's origin (bounds top 14 with its rolled end, plus the mattress type's 2). **Fail**, fixed in data (`sleepingbag` type, 3 lower). |
| Retest (21 November) | With the `sleepingbag` type and the alignment reset: no vibration (owner). **Pass**. |

### 19 November 2026: owner, 1.10.163 (GOG), jitter

| | |
|---|---|
| Setup | 4Stim 0.5.0 beta with the 1.10.163 fixes, Fallout 4 1.10.163 (GOG), F4SE 0.6.23; FO4 Faster HDT-SMP only (no FO4SMP: V1 is 1.11.240 only). |
| Steps | Standing scenes with the player and an NPC (00002F07), on and off a mattress; a table scene. |
| Expected | Both actors still on their spots. |
| Actual | Jitter in standing scenes (three videos). The log shows one `Scene lock: … off its spot, locking it again` per scene, at its start (52-78 units), and none after: the shaking stays under the lock's threshold. |
| Status | **Fail**: `bNoActorCollision` (the change from 18 November, taken out after that report) brought back, to be tested. |

### 19 November 2026: beta tester (riveth), 1.10.163, scenes ending and no erections

| | |
|---|---|
| Setup | 4Stim 0.5.0 beta with the 1.10.163 save-load fix, Fallout 4 1.10.163; A-Body 2 with SMP; NPCs from Diamond City Outskirts. |
| Steps | Scenes with the female player and several male NPCs; undressing scenes. |
| Expected | Scenes run to their end; erect physics on each male NPC. |
| Actual | (1) The save loads (the fix works). (2) Every scene that undressed the player ended: `Scene "OStim2PUndressBottom1MF": ending, 00000014 was hurt (20 health lost)` right after `Undress: 00000014 … "Hooded Rags"` (the item raises Health by 20). (3) Two NPCs (4822AB23, 2406388A) never got erect physics: `not swapped: FSMP has no active physics on it` at scene start, never asked again; others from the same mod worked. |
| Status | **Fail**: both fixed in code (Health's damage modifier for `bEndOnDamage`; the swap asked again while the scene lasts), to be retested. |

### 19 November 2026: beta tester, 1.10.163, crash on save load

| | |
|---|---|
| Setup | 4Stim 0.5.0 beta, Fallout 4 1.10.163, F4SE 0.6.23, Buffout 4; the tester's load order. |
| Steps | Load a save. |
| Expected | The save loads (`kPostLoadGame` handled). |
| Actual | Crash in `4Stim.dll`: `Core::OnMessage` (kPostLoadGame) > `Undress::QueryPapyrusUndressing` > `Compat::DispatchStaticCall` > CommonLibF4's `IVirtualMachine::DispatchStaticCall` copying a `std::function` (`call [rax]`, rax 0), read with the beta's PDB. 4Stim's 1.10.163 layout of the arguments was converted again by CommonLibF4 (`msvc::with_native_function`, from the asdasdduck merge). |
| Status | **Fail**: fixed in code (4Stim `compat/ScrapFunction.h`, CommonLibF4 `0064693`), to be retested on 1.10.163. |

### 18 November 2026: beta tester (GranMasterYawn), jitter

| | |
|---|---|
| Setup | 4Stim 0.5.0 beta, Fallout 4 1.11.240, F4SE 0.7.9; the tester's load order. |
| Steps | Standing scenes with the player and an NPC (Standing Apart, Holding, Groping From Behind, Standing Behind); sitting scenes. |
| Expected | Both actors still on their spots. |
| Actual | Jitter in standing and sitting scenes, not in lying ones; again on replaying the scene and after leaving and restarting it. Log: `Scene lock: 001B19CA … was 36.3-38.6 units / 0.0 deg off its spot, locking it again` every few seconds; the pair shared the player's collision group (`IgnorePairCollision: 00000014 filter 0008001E -> 0008001E, 001B19CA filter 051F001E -> 0008001E`). |
| Status | **Pass** on retest: not a 4Stim bug (two SMP plugins). Known problem added to docs/BETA.md. |
| Retest (19 November) | Same beta build, Bingle's FO4 Faster HDT-SMP turned off (FO4SMP alone): the jitter is gone (tester, through the owner). The cause was running two SMP plugins; the `bNoActorCollision` change made for it was taken out, untested (owner). |
| Also | `Physics: 00000014 not swapped: FSMP has no active physics on it`, at scene start and end. **Not 4Stim**: the tester runs FO4SMP V1 *and* FO4 Faster HDT-SMP. FO4SMP's log stops stepping at the first load (`Frame step: paused (… timer disabled 122934 …)`, never `resumed`) and builds no physics for anyone, so its `HasPhysicsSystem` answers false. V1 reads the game timer's `disabledLastTime` (+0x38 in 1.11.240) as its disable counter (+0x48); FO4SMP V1.1 (24d9b58) reads +0x48. Advice: run one SMP plugin. |

### 15-17 November 2026: builds (CommonLibF4 merge, OStim's November data, menu pages)

| | |
|---|---|
| Steps | `xmake build -r` with CommonLibF4 `4stim/combined` (asdasdduck's fork merged), OStim NG's November data, and the F4SE Menu Framework pages. |
| Actual | MSVC warnings only (C4834 and C4456 in the merged `Actor.cpp`, C4996 and C4099 from the framework's header), all fixed. |
| Status | **Built**; not yet run in game (TEST_PLAN.md 12.5 for the pages). |

### 12 November 2026: strap-on, timing, EvaluatePackage

| | |
|---|---|
| Steps | `Intended gender only` off; two women (Cait, FF01E414), a strap-on scene; then a scene with the player, picking new scenes and scenes played before. `iEvaluatePackage=2`. |
| Expected | The strap-on goes on and its wearer reads "has no penis" throughout (7.4); timing lines for each pick; NPCs back on their own packages at the end. |
| Actual | `Equip objects: 00079305 puts on "ostimstrapon"`; no `Actor properties` change for her all scene; penis aim on the strap-on. Timing: 11-16 ms pick to task, `PlayIdle` 0.2-0.4 ms; the next frame 43-119 ms on a scene's first play, 4 ms when played before. `EvaluatePackage (scene end)`: package already the NPC's own before the call and after. |
| Status | **Pass** (roadmap 2b.6, 2b.7 done). The first-play hitch is known and kept for beta (owner). |

### 12 November 2026: futa detection, Futanari FEV test patch

| | |
|---|---|
| Steps | Futanari FEV with 4Stim's test patch: a futa made with the mod's stim, scenes with Cait; a tongue scene; the mod's Cure. |
| Expected | The futa reads "has a penis" while clothed and naked; straight scenes; the penis stays on through tongues; the Cure removes it for good. |
| Actual | Futa: `has a penis, "sex" from Futanari FEV - worn.json` (with `carried`); straight scenes picked. Tongue: `lost 1 item(s) … putting back` the penis and scarves. Cure: penis gone and stayed gone (after the patched Cure found the mod's list). Clothed men: "has a penis" (the body check can only add one). |
| Status | **Pass** after fixes in this run: clothed men read as "no penis" (Fail, fixed), the futa lost while clothed (Fail, fixed with `carried`), the penis knocked off by tongues (Fail, fixed). The patch is test material only. |

### 11 November 2026: Goodneighbor crash

| | |
|---|---|
| Steps | Entering Goodneighbor. |
| Actual | Two crashes, both in Goodneighbor's visibility code (`BGSGrassManager::RemoveCellGrass` through Addictol's `BSPreCulledObjects` module; the distant fade for loaded cells), around PRP's Goodneighbor cells. 4Stim idle, not on either stack. |
| Status | **Not 4Stim** (external: Addictol's pre-culled objects and PRP). |

### 10 November 2026: direct natives, body check, scene events

| | |
|---|---|
| Steps | `bDirectNatives=1`; scenes with differently sized actors; the picker near men and women; an add-on registered for scene events. |
| Actual | Sizes right (`SetScale` direct). `Penis from body:` men by their naked body (`skinned to Penis_Offset_SMP`), women none. `Scene events: actors reach Papyrus as Actor[] (2 actor(s)): fine`. The picker first softlocked (the body check queued itself for ever off the main thread): fixed the same day. Bag of Dicks' penis read and kept on. |
| Status | **Pass** after the softlock fix (roadmap 2.9, 2b.6, 2b.7). |

### 8 November 2026: code restructure

| | |
|---|---|
| Steps | Each restructure stage built and played (namespaces, natives by script, settings table, `main.cpp` split, the scheduler). |
| Actual | Builds; scenes start, play and end as before. |
| Status | **Pass** (roadmap 2b.1-2b.3, 2b.5). |

### 7 November 2026: alpha fixes

| Problem (roadmap) | Result |
|---|---|
| 2.1 Actor missing from a scene (camera fade) | **Pass** |
| 2.3 Actors shaking in chair scenes | **Pass** |
| 2.4 A-Body erect physics not swapping on the player | **Pass**: swaps to `MaleBodyHard.xml` at each scene start and back at the end |
| 2.5 Penis left at an odd angle after scenes | **Pass** for the bend; mid-scene aim is animation-level |
| 2.8 NPCs talk during scenes | **Pass** |
| 2.15 No erections on non-SMP bodies | **Pass** (confirmed by a tester) |

### 23-25 October 2026: alpha testers

The problems found are roadmap 2.1-2.16 (Phase 2), with their status
there. Still open from them: 2.2 (weapon drawn: built, untested), 2.6
(tongue position: untested), 2.7 (penis clipping: animation-level), 2.11
(first person: not tested in 0.4, owner), 2.12 and 2.16 (1.10.163 tester:
need their logs with the current build).

## 4Affinity in the owner's game (2026-12-11, NG, heavy load order)

- Works: names and lists on the Companions page; modded companions found (Mollie, Darlene, Ivy, Nora, Buttons, Molly); followers without CompanionActorScript logged and ignored; the sleep chance (Cait 48%, rolled 29, scene started); romance scenes for Cait and Mollie.
- Fail: the romance scenes started minutes after the romance (in Diamond City). Cause found in code: InDialogue used GetDialogueTarget, which keeps naming the last person talked to, so the offer waited until the player talked to someone else. Fixed (IsTalking / IsInScene, capped); offers now drop after 120 s instead of firing later elsewhere.
- Fail: no threshold offers for Mollie or Nora. Likely cause: the check needed CA_WantsToTalk to be seen (the vanilla talk queue), which modded companions may not use. Fixed: a new threshold that stands for two checks with no talk queued counts too.
- Not logged: Cait's Benign Intervention completion (COMCaitQuest completes at stage 255). The romance was detected in the same check and took the pending slot; the completion is now logged regardless.
- The Papyrus VM was overloaded at 10:35 PM (suspended stacks over the warning threshold, 146 of them Dixie:DixieBaseGameComments), which also delays any script's timers, 4Affinity's included.

- 4Affinity "Who joins you?" (2026-12-16): the box came up after sleeping with four companions passing (Cait, Mollie, Nora, Molly at 100%/28%), but with one blank name button and Nobody. Cause: the chooser's aliases lacked Stores Text (0x100), which an alias needs for its name in <Alias=...>; four identical empty buttons showed as one. Fixed in the plugin (Optional | Stores Text | Allow Reserved); retest.

- 4Affinity group chooser (2026-12-16, 11:11 PM): four buttons for four companions (the conditions and the button numbering work: ticking the first and Start chose Cait), but the names are still blank with Stores Text set. Cait then "can't start now": she was talking or in a scene as the player woke (the check gave up at once). Next build: the names also in the box's text (to tell whether buttons take text replacement at all), a "chooser: running ..., alias 0 holds ..." log line, and up to 30 s of waiting for companions to finish talking, with the reason logged.

- 4Affinity chooser (2026-12-17, 12:52 PM): with the names also in the text, the text showed Cait, Mollie Goodweather and Nora, the empty slots as "[...]", and the buttons still blank; log "chooser: running True, alias 0 holds CaitRef". So Fallout 4 fills <Alias=...> in a message's text but not in its buttons. Now one message per count (2-8) with the names numbered in the text and numbered buttons.

- 4Affinity group chooser **passed** (2026-12-17, 3:32 PM): "Who joins you?" listed 1. Cait, 2. Mollie Goodweather, 3. Nora with [X] / [  ] number buttons, Start and Nobody (screenshot). Ticking 1 and 3 and Start: log "chose Cait, Nora", "thread 0 starting with Cait, Nora", started OStimChair3PSittingStandingMFF (a threesome on a chair), ended 31 s later.

- 4Affinity / furniture (2026-12-18, 2:57 PM): after sleeping, 4Stim's furniture question listed table, shelf, chair, cooking pot and bench but no bed. Owner: two NPCs were sleeping in the bed, and furniture in use is skipped (as OStim's isInUse). Now furniture the scene's own actors are in still counts when the cast is known first. Also: the picker path fell back (Unbound native HasScenePickerWith): 4Stim.dll was built from the C: clone at 9290e4c (pulled Dec 2), before OpenScenePickerWith.

- Jetpack in a scene (2026-12-21): with the jump button taken out of 4Stim's input, the Gutsy Thruster still fired when A picked a scene; the shaking came back later. The Thruster is an OMOD enchantment with an engine Jetpack-archetype effect (per the owner's Gutsy Thruster / Workshop Plus flight fix notes), which reads jump itself. Now items giving a Jetpack effect come off at the scene's start and go back on after.

- Jetpack in a scene, again (2026-12-22, 8:14 PM): the player still hopped up to 165 units a few seconds into each scene and was put back (Player hold), and the backpack wasn't taken off: no "takes off what gives them a jetpack" line. With the owner's Gutsy Thruster / Workshop Plus flight fix installed, the jetpack effect comes from an ability spell a script adds, not from the backpack's enchantment, so the item check found nothing. Now abilities giving a jetpack are taken away for the scene too, and each jetpack effect found is logged.

- Jetpack abilities in a scene **passed** (2026-12-22, owner): with the d7a96f9 build and FourStimUndress compiled, the Gutsy Thruster no longer fires in scenes (no hops) and works again afterwards. Log not kept (the game was restarted).

- Owner, 2026-12-22:
  - 4Affinity after sleeping with 4Stim's picker (4.8i) and the companions' bed in the furniture list: **passed**.
  - No greetings in player scenes (2.32): **passed with companions** (none interrupted); still to check among non-companion NPCs in a populated place.
  - Message box in a scene (2.30): treated as done until a Sim Settlements 2 notification turns up in a scene again (rare); not yet seen.

- Owner, 2026-12-22: save and load mid-scene passed in the early phases; combat ending a scene works. Cell transitions (11) still to test. fTransitionLead stays at OStim's 0 (the flash came with the jetpack, now handled). The 15 updated OStim scenes were reconverted (AnimBridge).

- Threesome, Nora not animating (2026-12-24, 11:55 PM): every PlayIdle reported ok for all three, but Nora (21001735) stayed in one pose: the scene check showed her with her weapon out and no idle the whole scene, and the scene guard gave up putting it away after 3 tries. She wears the Gutsy backpack with the flight fix's jetpack ability, which 4Stim had just taken away (0.3 s before she drew). Now jetpacks are only taken from the player (the only one who presses jump).
