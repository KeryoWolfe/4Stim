# 4Affinity

An example mod for 4Stim's Papyrus API (docs/API.md). It's a small, complete mod you can install and play, and its script shows how another mod starts and follows 4Stim scenes.

**What it does.** It uses the vanilla companion affinity system:

- **After an affinity talk.** When a companion reaches Admiration (or Infatuation, set in the MCM), they come to talk, as in the vanilla game. When that conversation is over, a message asks *"Spend some time together?"* **Yes** starts a 4Stim scene with you and the companion; **Not now** leaves it. Each threshold is offered once per companion.
- **After a personal quest.** Some affinity talks start the companion's own quest: Cait's *Benign Intervention*, Curie's *Emergent Behavior*, MacCready's *Long Road Ahead*, Nick's *Long Time Coming*. While that quest runs, nothing is offered after the talk; the offer comes once the quest is completed (with the same MCM settings as the threshold offer).
- **After the romance check.** When you pass the companion's romance (charisma) check, the scene starts as soon as the conversation closes. The MCM can change this to asking first, or to nothing.
- **After sleeping.** When you sleep (and aren't woken early) with your companion nearby, they may join you: the chance is their affinity as a percentage of Infatuation. Vanilla affinity runs to 1000 at Infatuation, so 250 affinity is a 25% chance, 500 (Admiration) is 50%, and Infatuation is every time. The scene starts a couple of seconds after you wake, without asking. MCM: off, any companion, or romanced companions only.
- **Leaving companions out.** The MCM's **Companions** page lists your companions in two lists, female and male, each with their affinity (", following" marks who's with you now) and an **Included** switch. Above them, **Female companions** and **Male companions** switches turn a whole list off (and hide it): turn one off for female or male only. The offer also has a third button, **Never with them**. A companion left out gets no offers and no scene after sleeping; **Include everyone again** brings them all back.
- **Several companions at once.** Every follower on the vanilla affinity system is watched, not only the vanilla companion slot, so multiple-follower mods work: each gets their own offers. After sleeping, every nearby companion rolls; if one passes they join you, and if several do (everyone at 100% always does) 4Stim's own picker opens with just those listed (`FourStim.OpenScenePickerWith`): tick one or more, then its furniture, position and scene steps as with the hotkey; picking several makes a group scene (a threesome or more). Closing it skips it. With a 4Stim older than 1.0.0, a "Who joins you?" box lists them by number instead.
- **Afterwards.** Optionally, the companion gains some affinity if they climaxed (MCM; off by default).

**Modded companions.** The vanilla companions (and Longfellow, Gage and Ada when their DLC is installed) are listed from the start. Anyone else who uses the vanilla affinity script (`CompanionActorScript`), modded companions included, is added the first time they follow you (Followers' ActiveCompanions or Game.GetPlayerFollowers), with nothing to set up; the Papyrus log says "found a new companion on the affinity system", or, for a follower without it, "follows you but has no CompanionActorScript (no affinity): ignored". Female or male comes from the companion's base record; Ada, whose record is flagged male as a robot, is listed as female. Companions on their own affinity system (or none) are ignored.

It doesn't change any vanilla dialogue, scene or quest, so it works with companion mods and dialogue overhauls. It watches the actor values the vanilla `CompanionActorScript` sets (`CA_HighestThreshold`, `CA_WantsToTalk`, `CA_IsRomantic`) and waits until the conversation has closed.

Not offered:
- after a talk for a threshold you'd already reached when you installed it;
- while a romance is open but not taken (a failed check, or "maybe later");
- for companions without affinity (Dogmeat, most modded followers).

Who can take part is 4Stim's call: a companion 4Stim has no actor type for (a robot, say) gets "4Stim can't start a scene with your companion", and `4Stim.log` says why.

## Requirements

- 4Stim 1.0.0 or later, with 4Stim.esl enabled.
- Mod Configuration Menu (for the settings page; the mod works without it, on its defaults).

## Install

Install as a mod (`4Affinity.esp`, `Scripts\FourAffinityQuest.pex`, `MCM\Config\4Affinity\config.json`) and enable `4Affinity.esp`. It's a light plugin, so it takes no load order slot. It can be added to a game in progress.

## Settings (MCM, "4Affinity")

| Setting | Global | Default |
|---|---|---|
| Offer a scene at: Never / Admiration / Infatuation | `FourAffinity_ThresholdOffer` | Admiration |
| Romanced companions only | `FourAffinity_RomancedOnly` | off |
| When the romance check passes: Nothing / Ask / Start the scene | `FourAffinity_RomanceMode` | Start the scene |
| After sleeping, companion may join you: Off / Any companion / Romanced companions only | `FourAffinity_SleepMode` | Any companion |
| Female companions, Male companions (Companions page switches) | `FourAffinity_Female`, `FourAffinity_Male` | on, on |
| Each companion's Included switch, Include current companion, Include everyone again (Companions page) | per companion, in the save | everyone included |
| Affinity when they climax (0 to 100) | `FourAffinity_AffinityReward` | 0 |
| Offer a scene now (button) | | |

Without the MCM, set them in the console: `set FourAffinity_RomanceMode to 1`.

## Testing it quickly

- **The offer itself:** use the MCM's **Offer a scene now**, or type `cgf "FourAffinityQuest.TestOffer"` in the console, with a companion following you.
- **A threshold:** click the companion in the console and run `setav CA_Affinity 490`, then do something they like. The vanilla script checks thresholds when the companion reacts, so that reaction takes them to Admiration (500). Wait for them to come and talk, or talk to them.
- **After sleeping:** `setav CA_Affinity 1000` on the companion (100%), then sleep with them nearby. The log has `slept, ... % chance, rolled ...` each time.
- **Romance:** do the same with `setav CA_Affinity 990` for Infatuation (1000), and pass the charisma check in their talk.

The Papyrus log (`bEnableTrace=1`) has a `[4Affinity]` line for each step: watching whom, a talk done, a thread starting, starting, and ending.

## For modders: what the script shows

`Scripts\Source\User\FourAffinityQuest.psc` is commented for reading. The parts that use 4Stim:

**Starting a scene** (`StartScene`): build a thread with the player and the companion, tag it with metadata so the end event can recognise it, and start it. 4Stim picks the furniture and the scene, and runs OStim's player start flow, so the scene waits until the conversation has closed.

```papyrus
Actor[] actors = new Actor[2]
actors[0] = Game.GetPlayer()
actors[1] = akWho
int builder = FourThreadBuilder.Create(actors)        ; -1: not eligible
FourThreadBuilder.SetMetadataCSV(builder, "4affinity,romance")
int thread = FourThreadBuilder.Start(builder)         ; -1: couldn't start
```

**Is someone already in a scene** (`CanStart`): `FourActor.GetThreadID(actor) < 0`.

**Following the scene** (`Setup` and the `On...` functions): mod events. Register again on every game load, and note the callbacks are `Function`s, not `Event`s:

```papyrus
FourModEvents.RegisterForModEvent(self, "4stim_thread_start", "OnThreadStart")
FourModEvents.RegisterForModEvent(self, "4stim_actor_orgasm", "OnActorOrgasm")
FourModEvents.RegisterForModEvent(self, "4stim_thread_end", "OnThreadEnd")

Function OnThreadEnd(string asEventName, string asJson, float afThreadID, Form akSender)
	string[] metadata = FourJSON.GetMetadata(asJson)
	if !metadata || metadata.Find("4affinity") < 0
		return  ; someone else's scene
	endif
	Actor[] actors = FourJSON.GetActors(asJson)
EndFunction
```

**Personal quests of other companions.** A companion mod whose affinity talk starts a quest can tell 4Affinity, so it waits for that quest instead of offering after the talk:

```papyrus
FourAffinityQuest affinity = Game.GetFormFromFile(0x800, "4Affinity.esp") as FourAffinityQuest
if affinity
	affinity.RegisterPersonalQuest(MyCompanionBase, MyCompanionQuest)
endif
```

The four vanilla ones were read from Fallout4.esm: each is started by the companion's `COM...` quest (COMCait, COMCurie, COMMacCready, COMNick). Far Harbor's Longfellow's cabin quest is started by the main quest, not by affinity, so it isn't one.

**How the Companions page lists companions.** MCM pages are fixed in `config.json`, so they can't add a row for a companion a mod adds. The page has 16 rows per list instead, each a text and a switch bound to script properties (`F3Text`, `F3Included`). MCM only reads and writes **Auto** properties, so the script fills them in: when the game loads, and when you open the page (MCM's `OnMCMMenuOpen` event, then `MCM.RefreshMenu`). When you flip a switch, `OnMCMSettingChange` tells the script, which applies it to that companion. The config needs `"minMcmVersion": 2` or higher for script properties. Names come from F4SE's `GetDisplayName`, so compiling needs F4SE's script sources on the import path.

**Companions with their own affinity system.** Some companion mods attach the vanilla `CompanionActorScript` but run affinity themselves. Two kinds turned up in testing:

- *A copy of the vanilla script* (I'm Darlene: `VanessaActorScript`). It sets the same `CA_*` actor values, so 4Affinity reads them as for any vanilla companion; only the threshold data lives in the copy, so Admiration falls back to vanilla's 500.
- *Their own globals* (Companion Ivy). The vanilla script has no thresholds and `MaxAffinity` 0; her affinity is the global `_ivy_Affinity` (+1 per conversation, sleep or place she likes; her messages run to 100 "obsessed" and 120 "adores you") and her romance `_ivy_Affinity_LoveRelationShipEstablished`. 4Affinity registers her at start-up: her row shows "affinity N/100", 100 counts as 100% for the sleep chance, reaching 100 brings the offer, and her romance starting the scene works as for the vanilla companions.

Another mod can register its companion the same way:

```papyrus
FourAffinityQuest affinity = Game.GetFormFromFile(0x800, "4Affinity.esp") as FourAffinityQuest
if affinity
	affinity.RegisterCustomAffinity(MyCompanionBase, MyAffinityGlobal, 100.0, MyRomanceGlobal)
endif
```

**A list of names in a message box.** "Who joins you?" is one of seven messages (`FourAffinity_Choose2` to `Choose8`, one per number of companions) whose text lists `1. <Alias=Choice1>` ... : the game fills each with the name of what's in that alias of the message's owner quest (`FourAffinity_Chooser`). Buttons don't take `<Alias=...>` in Fallout 4 (in game they came out blank) and an empty alias shows as `[...]`, hence a message per count and numbered buttons. The script starts the chooser quest, `ForceRefTo`s each candidate into an alias, sets the matching `FourAffinity_ChoiceN` global (each button's condition), shows the message, and stops the quest. A message box takes one answer, so picking several is a loop: each number has two buttons, `[  ] N` (global 1) and `[X] N` (global 2); a number flips its global and the box comes back. `Start` shows while `FourAffinity_Picked` is above 0, and before starting a group the script asks `FourLibrary.GetRandomScene` whether 4Stim has a scene for that many (if not, it says so and asks again). `Show` returns the button's place among all of them, hidden ones counted: 2n and 2n+1 are companion n, 16 Start, 17 Nobody. The group scene is `StartSceneWith(companions, kind)`: the player plus all of them in one `FourThreadBuilder.Create`. The chooser is a separate quest because aliases added to a quest that's already running in a save never appear.

**Adding a real dialogue option instead.** This mod doesn't touch vanilla dialogue, but a companion mod that has its own topics can offer the scene there: call the same builder code from the topic's end fragment. 4Stim waits for the conversation to close before it places the actors, so starting the scene from a fragment is safe.

**Compiling.** The script imports the vanilla scripts (`CompanionActorScript`, `FollowersScript`, from the Creation Kit's `Scripts\Source\Base`) and 4Stim's API scripts (`Four*.psc`, from 4Stim's `Scripts\Source\User`). Put both folders on the compiler's import path.

**The plugin.** `4Affinity.esp` is written by `tools/make-affinity-plugin.py` in 4Stim's repository: a start-game-enabled quest with the script, four globals for the settings, and the message. The script reads them with `Game.GetFormFromFile`, so no properties need filling. Edit it in the Creation Kit or xEdit like any plugin.

## Licence

Part of 4Stim. Same licence as 4Stim (GPL-3.0, as OStim NG): copy it, learn from it, build on it.
