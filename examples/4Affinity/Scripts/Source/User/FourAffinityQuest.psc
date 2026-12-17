Scriptname FourAffinityQuest extends Quest

; 4Affinity: an example mod for 4Stim's Papyrus API (docs/API.md).
;
; When a companion's affinity talk ends (a threshold such as Admiration or
; Infatuation was reached and the companion has said their piece), it asks
; whether to spend some time together, and on "Yes" starts a 4Stim scene with
; the player and the companion. When the player passes the romance check, it
; starts the scene straight away (or asks, by the MCM setting).
;
; Some affinity talks start the companion's personal quest (Cait's Benign
; Intervention, Curie's Emergent Behavior, MacCready's Long Road Ahead, Nick's
; Long Time Coming). Then nothing is offered after the talk; the offer comes
; once that quest is completed (the owner's call). Other mods can add theirs
; with RegisterPersonalQuest.
;
; After the player sleeps, the companion may join them: the chance is their
; affinity as a percentage of Infatuation (1000 in vanilla), so 250 affinity is
; a 25% chance and Infatuation is every time.
;
; Companions can be left out: "Never with them" on the offer, or the MCM's
; Companions page, which lists them split into female and male, with a switch
; each, and can limit 4Affinity to female or male companions only. The vanilla
; companions (and the DLC ones installed) are listed from the start; any other
; actor with CompanionActorScript (a modded companion on the vanilla affinity
; system) is added the first time they're your companion.
;
; It doesn't edit any vanilla dialogue or scene: it watches the companion's
; affinity actor values (the ones CompanionActorScript sets) and waits until
; the conversation has closed. A modder adding a real dialogue option would
; call StartScene() from the topic's end fragment instead; 4Stim waits for the
; conversation to close before it places the actors.
;
; What it shows of the API:
;   FourThreadBuilder  Create, SetMetadataCSV, Start (StartScene)
;   FourStim           HasScenePickerWith, OpenScenePickerWith (AfterSleep)
;   FourThread         HasMetadata, GetActors (OnThreadStart)
;   FourActor          GetThreadID (CanStart)
;   FourModEvents      RegisterForModEvent: 4stim_thread_start,
;                      4stim_actor_orgasm, 4stim_thread_end (Setup)
;   FourJSON           GetMetadata, GetActors (OnThreadEnd)
;
; Settings are globals in 4Affinity.esp, set in its MCM page.

; --- Forms in 4Affinity.esp (tools/make-affinity-plugin.py) ---------

string PLUGIN = "4Affinity.esp" const
int ID_QUEST = 0x800 const
int ID_THRESHOLD_OFFER = 0x801 const  ; 0 never, 1 Admiration, 2 Infatuation
int ID_ROMANCE_MODE = 0x802 const     ; 0 off, 1 ask, 2 start the scene
int ID_ROMANCED_ONLY = 0x803 const    ; 1: threshold offers only for a romanced companion
int ID_AFFINITY_REWARD = 0x804 const  ; affinity added when the companion climaxed
int ID_OFFER_MESSAGE = 0x805 const    ; "Yes" / "Not now"
int ID_SLEEP_MODE = 0x806 const       ; after sleeping: 0 off, 1 any companion, 2 romanced only
int ID_FEMALE = 0x808 const           ; 1: female companions take part (MCM switch)
int ID_MALE = 0x809 const             ; 1: male companions take part (MCM switch)
int ID_CHOICE_GLOBAL = 0x80A const    ; 80A..811: 1 while that chooser row shows a companion, 2 picked
int ID_CHOOSE_MESSAGE = 0x815 const   ; 815..81B "Who joins you?" for 2..8: names numbered, [  ] / [X] 1..8, Start, Nobody
int ID_PICKED_GLOBAL = 0x814 const    ; how many are picked in the chooser (Start shows above 0)
int ID_CHOOSER_QUEST = 0x813 const    ; its aliases Choice1..8 give the names
int CHOICES = 8 const
int BUTTON_START = 16 const  ; the chooser's buttons: 2n / 2n+1 companion n (not picked / picked), then these
int BUTTON_NOBODY = 17 const
int SLOTS = 16 const                  ; rows per list on the MCM's Companions page

; --- State -------------------------------------------------------------------

Struct CompanionRecord
	Actor Who
	bool Romantic = false
	{IsRomantic() when last checked}
	float OfferedTier = 0.0
	{the highest CA_HighestThreshold already offered for (or there when first seen)}
	bool SawTalk = false
	{CA_WantsToTalk was above 0 since the last offer: an affinity talk was queued}
	int Pending = 0
	{an offer waiting for the conversation to close: PENDING_...}
	bool QuestDone = false
	{their personal quest was completed when last checked}
	bool Excluded = false
	{left out: nothing is offered or started with them}
	int Quiet = 0
	{checks in a row out of dialogue}
	int ShownAffinity = -100000
	{the affinity their Companions row shows}
	int TierTicks = 0
	{checks in a row that saw a new threshold with no talk queued}
	int DialogueTicks = 0
	{checks in a row that saw them in a scene}
	float PendingSince = 0.0
	{real time the offer started waiting}
	bool CustomSynced = false
	{snapshot taken from their own affinity system (see CustomAffinity)}
EndStruct

; A companion with their own affinity system instead of the vanilla one: their
; affinity and romance read from globals (RegisterCustomAffinity).
Struct CustomAffinity
	ActorBase Who
	GlobalVariable Affinity
	{their affinity value}
	float Full = 100.0
	{the value that counts as 100% (the sleep chance, the offer)}
	GlobalVariable Romance
	{1 while you're in a romance with them}
EndStruct

; A companion's personal quest started by an affinity talk.
Struct PersonalQuest
	ActorBase Who
	Quest Personal
EndStruct

int PENDING_NONE = 0 const
int PENDING_THRESHOLD = 1 const
int PENDING_ROMANCE = 2 const
int PENDING_QUEST = 3 const

int TIMER_POLL = 1 const
int TIMER_SLEEP = 2 const
float WAKE_WAIT = 30.0 const   ; seconds to wait after sleeping for a companion to finish talking
float SLEEP_DELAY = 2.0 const  ; seconds after waking, for the sleep menu and fade to clear
float POLL_IDLE = 5.0 const   ; a companion with the player, nothing happening
float POLL_WATCH = 1.0 const  ; in a conversation, or an offer waiting
int QUIET_TICKS = 2 const     ; seconds out of dialogue before an offer shows
float MAX_DISTANCE = 2000.0 const
float PENDING_TIMEOUT = 120.0 const  ; seconds an offer waits for the right moment, then it's dropped
int SCENE_TICKS = 60 const           ; a scene longer than this many checks isn't a conversation

CompanionRecord[] Records
Actor[] FemaleOverrides  ; listed as female though their base isn't (Ada, a robot)
PersonalQuest[] PersonalQuests
CustomAffinity[] CustomAffinities
Actor[] Following        ; every follower on the affinity system with the player now
Actor[] SkippedFollowers ; followers without it, logged once each
Actor SleepCompanion
Actor[] SleepCandidates  ; everyone whose roll passed, when more than one did

int ActiveThread = -1
Actor ActiveCompanion       ; the first companion in this mod's running scene
Actor[] ActiveCompanions    ; all of them (more than one after a group pick)
int[] ActiveClimaxes        ; each one's climaxes, by ActiveCompanions' index
int CompanionClimaxes = 0   ; climaxes of any of them

; --- Start-up ----------------------------------------------------------------

Event OnInit()
	RegisterForPlayerSleep()
	RegisterForRemoteEvent(Game.GetPlayer(), "OnPlayerLoadGame")
	RegisterForCustomEvent(FollowersScript.GetScript(), "CompanionChange")
	Setup()
EndEvent

Event Actor.OnPlayerLoadGame(Actor akSender)
	Setup()
EndEvent

Function Setup()
	RegisterForPlayerSleep()  ; for saves made before it was added; registering again is harmless
	; 4Stim's mod event registrations last until a game is loaded, as SKSE's:
	; register again every load (docs/API.md, "Mod events").
	FourModEvents.RegisterForModEvent(self, "4stim_thread_start", "OnThreadStart")
	FourModEvents.RegisterForModEvent(self, "4stim_actor_orgasm", "OnActorOrgasm")
	FourModEvents.RegisterForModEvent(self, "4stim_thread_end", "OnThreadEnd")
	ActiveThread = -1
	ActiveCompanion = None
	ActiveCompanions = None
	ActiveClimaxes = None
	SleepCompanion = None
	AddVanillaPersonalQuests()
	AddKnownCustomAffinities()
	AddVanillaCompanions()
	RemoveDuplicateRecords()
	SyncCustomRecords()
	UpdateFollowing()
	RegisterForMCM()
	RefreshMCM()
	StartTimer(POLL_IDLE, TIMER_POLL)
	Log("ready, following you: " + Following)
EndFunction

; --- Which companions ---------------------------------------------------------
;
; Every follower counts, not only the vanilla "Companion" slot: mods that let
; several companions follow (and modded companions) put them in Followers'
; ActiveCompanions or among Game.GetPlayerFollowers(). Any of them with
; CompanionActorScript (the vanilla affinity system) is watched and listed on
; the Companions page; the others are logged once and ignored.

Event FollowersScript.CompanionChange(FollowersScript akSender, Var[] akArgs)
	UpdateFollowing()
	StartTimer(POLL_WATCH, TIMER_POLL)
EndEvent

Function UpdateFollowing()
	Actor[] found  ; None until someone is found: Papyrus arrays start at one element
	FollowersScript followers = FollowersScript.GetScript()
	int i = 0
	int count = followers.ActiveCompanions.GetCount()
	while i < count
		found = AddFollower(found, followers.ActiveCompanions.GetAt(i) as Actor)
		i += 1
	endwhile
	Actor[] teammates = Game.GetPlayerFollowers()
	i = 0
	while teammates && i < teammates.Length
		found = AddFollower(found, teammates[i])
		i += 1
	endwhile

	; Dialogue events for whoever joined; drop them for whoever left.
	i = 0
	while Following && i < Following.Length
		if !found || found.Find(Following[i]) < 0
			UnregisterForRemoteEvent(Following[i], "OnPlayerDialogueTarget")
		endif
		i += 1
	endwhile
	bool added = false
	i = 0
	while found && i < found.Length
		if !Following || Following.Find(found[i]) < 0
			RegisterForRemoteEvent(found[i], "OnPlayerDialogueTarget")
			if !Records || Records.FindStruct("Who", found[i]) < 0
				Log("found a new companion on the affinity system: " + NameOf(found[i]) + " " + found[i])
				added = true
			endif
			RecordFor(found[i])
		endif
		i += 1
	endwhile
	Following = found
	if added
		RefreshMCM()
	endif
EndFunction

; Returns akFound with akWho added if they're on the affinity system.
Actor[] Function AddFollower(Actor[] akFound, Actor akWho)
	if !akWho || (akFound && akFound.Find(akWho) >= 0)
		return akFound
	endif
	if akWho as CompanionActorScript
		if !akFound
			akFound = new Actor[1]
			akFound[0] = akWho
		else
			akFound.Add(akWho)
		endif
	elseif !SkippedFollowers || SkippedFollowers.Find(akWho) < 0
		if !SkippedFollowers
			SkippedFollowers = new Actor[1]
			SkippedFollowers[0] = akWho
		else
			SkippedFollowers.Add(akWho)
		endif
		Log(NameOf(akWho) + " " + akWho + " follows you but has no CompanionActorScript (no affinity): ignored")
	endif
	return akFound
EndFunction

; The player started talking to a companion: check every second until it's over.
Event ObjectReference.OnPlayerDialogueTarget(ObjectReference akSender)
	Actor who = akSender as Actor
	if who && Following && Following.Find(who) >= 0
		Records[RecordFor(who)].Quiet = 0
		StartTimer(POLL_WATCH, TIMER_POLL)
	endif
EndEvent

; --- Watching the affinity values ----------------------------------------------

Event OnTimer(int aiTimerID)
	if aiTimerID == TIMER_POLL
		UpdateFollowing()
		float delay = POLL_IDLE
		bool affinityChanged = false
		int i = 0
		while Following && i < Following.Length
			Actor who = Following[i]
			float next = Check(who)
			if next < delay
				delay = next
			endif
			int row = RecordFor(who)
			int affinity = AffinityOf(who) as int
			if Records[row].ShownAffinity != affinity
				affinityChanged = true
			endif
			i += 1
		endwhile
		if affinityChanged
			RefreshMCM()  ; MCM reads the rows' texts when its menu opens: keep them current
		endif
		StartTimer(delay, TIMER_POLL)
	elseif aiTimerID == TIMER_SLEEP
		AfterSleep()
	endif
EndEvent

; --- After sleeping ------------------------------------------------------------

; Every nearby companion rolls. One passes: they join you. Several pass (all
; of them at 100% always do): "Who joins you?" lists just those, by name.
Event OnPlayerSleepStop(bool abInterrupted, ObjectReference akBed)
	int mode = Setting(ID_SLEEP_MODE)
	if abInterrupted || mode == 0
		return
	endif
	UpdateFollowing()
	SleepCompanion = None
	SleepCandidates = None
	int passed = 0
	int i = 0
	while Following && i < Following.Length
		Actor who = Following[i]
		CompanionActorScript ca = who as CompanionActorScript
		if ca && !(mode == 2 && !IsRomanticOf(who)) && IsAllowed(who) && CanStart(who)
			float chance = SleepChance(who)
			float roll = Utility.RandomFloat(0.0, 100.0)
			Log("slept, " + NameOf(who) + " affinity " + AffinityOf(who) + " = " + chance + "% chance, rolled " + roll)
			if roll < chance && passed < CHOICES
				if !SleepCandidates
					SleepCandidates = new Actor[1]
					SleepCandidates[0] = who
				else
					SleepCandidates.Add(who)
				endif
				passed += 1
			endif
		endif
		i += 1
	endwhile
	if passed == 1
		SleepCompanion = SleepCandidates[0]
		SleepCandidates = None
	endif
	if passed > 0
		StartTimer(SLEEP_DELAY, TIMER_SLEEP)
	endif
EndEvent

Function AfterSleep()
	Actor[] chosen
	if SleepCandidates && FourStim.HasScenePickerWith()
		; 4Stim's own picker, with just them listed: tick any of them, then
		; its furniture, position and scene steps. The "4affinity" metadata
		; tells this mod the scene is its own when it starts (OnThreadStart).
		Actor[] candidates = SleepCandidates
		SleepCandidates = None
		SleepCompanion = None
		Log("after sleeping: 4Stim's picker with " + NamesOf(candidates))
		FourStim.OpenScenePickerWith(candidates, None, "4affinity,sleep")
		return
	elseif SleepCandidates
		; An older 4Stim: this mod's own "Who joins you?" box.
		Actor[] candidates = SleepCandidates
		SleepCandidates = None
		chosen = ChooseCompanions(candidates)
		if !chosen
			Log("after sleeping: nobody chosen")
			return
		endif
	elseif SleepCompanion
		chosen = new Actor[1]
		chosen[0] = SleepCompanion
	endif
	SleepCompanion = None
	if !chosen
		return
	endif
	; A companion often says something as you wake (a comment, a scene): wait
	; for it, up to WAKE_WAIT seconds, instead of giving up.
	float waited = 0.0
	int i = 0
	while i < chosen.Length
		Actor who = chosen[i]
		if !who || !Following || Following.Find(who) < 0
			Log("after sleeping: " + NameOf(who) + " isn't following any more")
			return
		endif
		if !CanStart(who)
			Log("after sleeping: " + NameOf(who) + " can't start now (combat, too far, unloaded or in a scene): " + WhyNot(who))
			return
		endif
		if InDialogue(who) && waited < WAKE_WAIT
			Utility.Wait(1.0)
			waited += 1.0
		elseif InDialogue(who)
			Log("after sleeping: " + NameOf(who) + " still talking or in a scene after " + waited + " s (talking " + who.IsTalking() + ", in a scene " + who.IsInScene() + ")")
			return
		else
			i += 1
		endif
	endwhile
	if waited > 0
		Log("after sleeping: waited " + waited + " s for them to finish talking")
	endif
	StartSceneWith(chosen, "sleep")
EndFunction

; "Who joins you?": the candidates' names, numbered, in the message's text
; (<Alias=ChoiceN>, filled from the chooser quest's aliases: owner quest
; FourAffinity_Chooser), and two buttons per number: "[  ] 1" while its
; FourAffinity_ChoiceN global is 1, "[X] 1" while it's 2. Buttons don't take
; <Alias=...> in Fallout 4 (in game they came out blank), hence the numbers.
; A message box takes one answer, so picking several is a loop: a number
; flips its mark and the box comes back; Start (shown once someone is
; picked) ends it with those picked, Nobody with none. Show returns the
; button's place in the message, hidden buttons counted: 2n / 2n+1 are
; companion n, then Start, then Nobody. The chooser is its own quest because
; aliases added to a quest already running in a save never appear; it's
; started for the message and stopped after.
Actor[] Function ChooseCompanions(Actor[] akCandidates)
	Quest chooser = Game.GetFormFromFile(ID_CHOOSER_QUEST, PLUGIN) as Quest
	int count = akCandidates.Length
	if count > CHOICES
		count = CHOICES
	endif
	; One message per count: buttons don't take <Alias=...> (only the text
	; does, and an empty alias shows "[...]"), so the text lists exactly
	; count names, numbered, and the buttons go by number.
	Message choose = Game.GetFormFromFile(ID_CHOOSE_MESSAGE + count - 2, PLUGIN) as Message
	GlobalVariable picked = Game.GetFormFromFile(ID_PICKED_GLOBAL, PLUGIN) as GlobalVariable
	if !chooser || !choose || !picked
		Actor[] first = new Actor[1]  ; an older 4Affinity.esp: the first one, as before
		first[0] = akCandidates[0]
		return first
	endif
	if !chooser.IsRunning()
		chooser.Start()
	endif
	int n = 0
	while n < CHOICES
		ReferenceAlias choice = chooser.GetAlias(n) as ReferenceAlias
		if choice
			if n < count
				choice.ForceRefTo(akCandidates[n])
			else
				choice.Clear()
			endif
		endif
		n += 1
	endwhile
	bool[] isPicked = new bool[8]  ; CHOICES
	int pickedCount = 0
	Actor[] result
	bool done = false
	int shows = 0
	while !done && shows < 50  ; 50: a guard, not a limit anyone reaches
		n = 0
		while n < CHOICES
			float value = 0.0
			if n < count
				value = 1.0
				if isPicked[n]
					value = 2.0
				endif
			endif
			(Game.GetFormFromFile(ID_CHOICE_GLOBAL + n, PLUGIN) as GlobalVariable).SetValue(value)
			n += 1
		endwhile
		picked.SetValue(pickedCount as float)
		if shows == 0
			ReferenceAlias first = chooser.GetAlias(0) as ReferenceAlias
			string filled = "no alias 0"
			if first
				filled = "alias 0 holds " + first.GetReference()
			endif
			Log("chooser: running " + chooser.IsRunning() + ", " + filled)
		endif
		int answer = choose.Show()
		shows += 1
		if answer >= 0 && answer < BUTTON_START
			int slot = answer / 2
			if slot < count
				isPicked[slot] = !isPicked[slot]
				if isPicked[slot]
					pickedCount += 1
				else
					pickedCount -= 1
				endif
			endif
		elseif answer == BUTTON_START && pickedCount > 0
			result = PickedOf(akCandidates, isPicked, count)
			if result.Length > 1 && FourLibrary.GetRandomScene(WithPlayer(result)) == ""
				; 4Stim has no scene for that many: say so and let them change the picks
				Debug.Notification("4Stim has no scene for " + (result.Length + 1) + " people. Pick fewer.")
				Log("after sleeping: no scene for " + (result.Length + 1) + " actors, asking again")
				result = None
			else
				done = true
			endif
		else
			result = None  ; Nobody (or the box closed)
			done = true
		endif
	endwhile
	n = 0
	while n < CHOICES
		(Game.GetFormFromFile(ID_CHOICE_GLOBAL + n, PLUGIN) as GlobalVariable).SetValue(0.0)
		n += 1
	endwhile
	picked.SetValue(0.0)
	chooser.Stop()
	if result
		Log("after sleeping: chose " + NamesOf(result))
	endif
	return result
EndFunction

; "Cait, Nora": their names, for the log.
string Function NamesOf(Actor[] akActors)
	string names = ""
	int n = 0
	while akActors && n < akActors.Length
		if n > 0
			names += ", "
		endif
		names += NameOf(akActors[n])
		n += 1
	endwhile
	return names
EndFunction

; The candidates whose box is ticked, in the box's order.
Actor[] Function PickedOf(Actor[] akCandidates, bool[] abPicked, int aiCount)
	Actor[] out
	int n = 0
	while n < aiCount
		if abPicked[n]
			if !out
				out = new Actor[1]
				out[0] = akCandidates[n]
			else
				out.Add(akCandidates[n])
			endif
		endif
		n += 1
	endwhile
	return out
EndFunction

; The player, then akCompanions: a scene's cast.
Actor[] Function WithPlayer(Actor[] akCompanions)
	Actor[] actors = new Actor[1]
	actors[0] = Game.GetPlayer()
	int i = 0
	while i < akCompanions.Length
		actors.Add(akCompanions[i])
		i += 1
	endwhile
	return actors
EndFunction

; Affinity as a percentage of Infatuation (CA_T1_Infatuation, 1000 in vanilla),
; 0 to 100: 250 affinity is 25, Infatuation or more is 100. For a companion on
; their own system, their value against its Full (Ivy: 100).
float Function SleepChance(Actor akWho)
	float full = FullOf(akWho)
	if full <= 0
		return 0.0
	endif
	float chance = AffinityOf(akWho) / full * 100.0
	if chance < 0
		return 0.0
	elseif chance > 100
		return 100.0
	endif
	return chance
EndFunction

; Infatuation's value for this companion: their InfatuationThreshold global
; (CA_T1_Infatuation, 1000), or 1000 when a companion leaves it unfilled.
float Function InfatuationValue(CompanionActorScript ca)
	if ca.InfatuationThreshold
		return ca.InfatuationThreshold.GetValue()
	endif
	return 1000.0
EndFunction

; One look at a companion; returns when to look again.
float Function Check(Actor who)
	CompanionActorScript ca = who as CompanionActorScript
	if !ca || ca.IsDead()
		return POLL_IDLE
	endif
	FollowersScript followers = FollowersScript.GetScript()
	int i = RecordFor(who)
	CompanionRecord rec = Records[i]

	float wantsToTalk = who.GetValue(followers.CA_WantsToTalk)
	if wantsToTalk > 0
		rec.SawTalk = true
	endif

	if InDialogue(who)
		rec.Quiet = 0
		rec.DialogueTicks += 1
		return POLL_WATCH
	endif
	rec.Quiet += 1
	rec.DialogueTicks = 0

	; Romance: RomanceSuccess() sets CA_IsRomantic to 1 once the charisma check passes
	; (a companion on their own system: their romance global).
	bool romantic = IsRomanticOf(who)
	if romantic && !rec.Romantic
		rec.Romantic = true
		rec.SawTalk = false
		rec.OfferedTier = Max(rec.OfferedTier, who.GetValue(followers.CA_HighestThreshold))
		if Setting(ID_ROMANCE_MODE) > 0
			rec.Pending = PENDING_ROMANCE
			Log(who + " romance passed")
		endif
	elseif !romantic && rec.Romantic
		rec.Romantic = false  ; they broke up
	endif

	; The personal quest: offered once it's completed.
	Quest personal = PersonalQuestOf(who)
	bool questRunning = personal != None && personal.IsRunning() && !personal.IsCompleted()
	if personal && !rec.QuestDone && personal.IsCompleted()
		rec.QuestDone = true
		Log(who + " personal quest " + personal + " completed")
		if rec.Pending == PENDING_NONE && WantsQuestOffer(romantic)
			rec.Pending = PENDING_QUEST
		endif
	endif

	; Thresholds: CA_HighestThreshold rises when a major threshold is reached, and
	; CA_WantsToTalk goes back to 0 when its talk has played (FinishedScene...).
	; Their own system (Ivy): offered once, when their affinity reaches its Full.
	int custom = CustomIndex(who)
	if custom >= 0
		float full = CustomAffinities[custom].Full
		if rec.Pending == PENDING_NONE && rec.OfferedTier < full && AffinityOf(who) >= full
			rec.OfferedTier = full
			if WantsQuestOffer(romantic)  ; the offer setting on, and Romanced only respected
				rec.Pending = PENDING_THRESHOLD
				Log(who + " affinity reached " + full + " on their own system")
			endif
		endif
	endif

	; A threshold talk queues CA_WantsToTalk (SawTalk). Companions that never queue
	; one (some modded ones talk in their own dialogue) count once the new
	; threshold has stood for two checks with no talk queued.
	float highest = who.GetValue(followers.CA_HighestThreshold)
	if custom < 0 && highest > rec.OfferedTier && wantsToTalk == 0
		rec.TierTicks += 1
	else
		rec.TierTicks = 0
	endif
	if custom < 0 && rec.Pending == PENDING_NONE && highest > rec.OfferedTier && wantsToTalk == 0 && (rec.SawTalk || rec.TierTicks >= 2)
		rec.TierTicks = 0
		rec.OfferedTier = highest
		rec.SawTalk = false
		if questRunning
			Log(who + " threshold talk done at " + highest + ", their quest " + personal + " is running: offered when it's completed")
		elseif WantsThresholdOffer(ca, highest, romantic)
			rec.Pending = PENDING_THRESHOLD
			Log(who + " threshold talk done at " + highest)
		endif
	endif

	if rec.Pending != PENDING_NONE && !IsAllowed(who)
		Log(who + " is left out: no offer")
		rec.Pending = PENDING_NONE
	endif
	if rec.Pending == PENDING_NONE
		rec.PendingSince = 0.0
		return POLL_IDLE
	endif
	float now = Utility.GetCurrentRealTime()
	if rec.PendingSince <= 0.0
		rec.PendingSince = now
	elseif now - rec.PendingSince > PENDING_TIMEOUT
		Log(who + " offer dropped: no good moment within " + (PENDING_TIMEOUT as int) + " s (combat, too far, unloaded or in a scene)")
		rec.Pending = PENDING_NONE
		rec.PendingSince = 0.0
		return POLL_IDLE
	endif
	if rec.Quiet < QUIET_TICKS || !CanStart(who)
		return POLL_WATCH
	endif
	int kind = rec.Pending
	rec.Pending = PENDING_NONE
	rec.PendingSince = 0.0
	if kind == PENDING_ROMANCE && Setting(ID_ROMANCE_MODE) == 2
		StartScene(who, "romance")
	else
		Offer(who, kind)
	endif
	return POLL_IDLE
EndFunction

bool Function WantsQuestOffer(bool abRomantic)
	if Setting(ID_THRESHOLD_OFFER) == 0
		return false
	endif
	return !(Setting(ID_ROMANCED_ONLY) == 1 && !abRomantic)
EndFunction

bool Function WantsThresholdOffer(CompanionActorScript ca, float afHighest, bool abRomantic)
	int mode = Setting(ID_THRESHOLD_OFFER)
	if mode == 0
		return false
	endif
	if Setting(ID_ROMANCED_ONLY) == 1 && !abRomantic
		return false
	endif
	; A romance the player failed or put off: don't push.
	if !abRomantic && ca.GetValue(FollowersScript.GetScript().CA_IsRomanceableNow) == 1
		return false
	endif
	float required = InfatuationValue(ca)
	if mode == 1
		required = AdmirationValue(ca)
	endif
	return afHighest >= required
EndFunction

; Admiration is the major threshold just below Infatuation (CA_T2_Admiration in
; the vanilla companions); read from the companion's own ThresholdData_Array.
float Function AdmirationValue(CompanionActorScript ca)
	float top = InfatuationValue(ca)
	float best = top
	bool found = false
	int i = 0
	while ca.ThresholdData_Array && i < ca.ThresholdData_Array.Length
		CompanionActorScript:ThresholdData data = ca.ThresholdData_Array[i]
		if data.IsMajorAffinityThreshold && data.Threshold_Global
			float value = data.Threshold_Global.GetValue()
			if value < top && (!found || value > best)
				best = value
				found = true
			endif
		endif
		i += 1
	endwhile
	if !found
		; No threshold data on this CompanionActorScript: a companion whose own copy
		; of the script holds it (Darlene's VanessaActorScript). Vanilla Admiration.
		return 500.0
	endif
	return best
EndFunction

; Talking, or in a scene (the vanilla affinity talks are scenes). Not
; GetDialogueTarget: it keeps naming the last person talked to after the
; conversation ends, so offers waited until the player spoke to someone else
; (in game: Cait's and Mollie's romance scenes started minutes later, right
; after talking to people in Diamond City). A scene running longer than
; SCENE_TICKS checks is an idle or ambient one, not the talk.
bool Function InDialogue(Actor akWho)
	if akWho.IsTalking()
		return true
	endif
	if !akWho.IsInScene()
		return false
	endif
	if !Records
		return true
	endif
	int i = Records.FindStruct("Who", akWho)
	return i < 0 || Records[i].DialogueTicks < SCENE_TICKS
EndFunction

; Why CanStart is false, for the log.
string Function WhyNot(Actor akWho)
	Actor player = Game.GetPlayer()
	if player.IsInCombat() || akWho.IsInCombat()
		return "combat"
	elseif !akWho.Is3DLoaded()
		return "not loaded"
	elseif akWho.GetDistance(player) > MAX_DISTANCE
		return "too far (" + akWho.GetDistance(player) + ")"
	elseif FourActor.GetThreadID(player) >= 0
		return "you're in a 4Stim scene"
	elseif FourActor.GetThreadID(akWho) >= 0
		return "in a 4Stim scene"
	endif
	return "nothing"
EndFunction

bool Function CanStart(Actor akWho)
	Actor player = Game.GetPlayer()
	if player.IsInCombat() || akWho.IsInCombat() || !akWho.Is3DLoaded()
		return false
	endif
	if akWho.GetDistance(player) > MAX_DISTANCE
		return false
	endif
	return FourActor.GetThreadID(player) < 0 && FourActor.GetThreadID(akWho) < 0
EndFunction

; --- Offering and starting -----------------------------------------------------

; Buttons: 0 Yes, 1 Not now, 2 Never with them.
Function Offer(Actor akWho, int aiKind)
	Message offerMessage = Game.GetFormFromFile(ID_OFFER_MESSAGE, PLUGIN) as Message
	if !offerMessage
		return
	endif
	int answer = offerMessage.Show()
	if answer == 0
		string kind = "threshold"
		if aiKind == PENDING_ROMANCE
			kind = "romance"
		elseif aiKind == PENDING_QUEST
			kind = "quest"
		endif
		StartScene(akWho, kind)
	elseif answer == 2
		SetExcluded(akWho, true)
		Debug.Notification("4Affinity won't offer scenes with " + NameOf(akWho) + " again (the MCM can undo this).")
	endif
EndFunction

; The API call this example is about. asKind goes in the thread's metadata, so
; the end event can tell this mod's scenes from others.
int Function StartScene(Actor akWho, string asKind)
	Actor[] companions = new Actor[1]
	companions[0] = akWho
	return StartSceneWith(companions, asKind)
EndFunction

; The same with any number of companions: the player and all of them in one
; scene (a threesome or more). 4Stim picks a scene that fits the cast; the
; builder takes any number of actors.
int Function StartSceneWith(Actor[] akCompanions, string asKind)
	Actor[] actors = WithPlayer(akCompanions)
	int builder = FourThreadBuilder.Create(actors)
	if builder < 0
		Debug.Notification("4Stim can't start a scene with your companion.")
		Log(NamesOf(akCompanions) + " not eligible (4Stim.log says why)")
		return -1
	endif
	FourThreadBuilder.SetMetadataCSV(builder, "4affinity," + asKind)
	int thread = FourThreadBuilder.Start(builder)
	if thread < 0
		Debug.Notification("4Stim couldn't start the scene.")
		Log("Start failed for " + NamesOf(akCompanions))
		return -1
	endif
	ActiveThread = thread
	ActiveCompanion = akCompanions[0]
	ActiveCompanions = akCompanions
	ActiveClimaxes = new int[1]
	while ActiveClimaxes.Length < akCompanions.Length
		ActiveClimaxes.Add(0)
	endwhile
	CompanionClimaxes = 0
	Log("thread " + thread + " starting with " + NamesOf(akCompanions) + " (" + asKind + ")")
	return thread
EndFunction

; --- 4Stim's mod events (Functions, not Events: docs/API.md) ------------------

Function OnThreadStart(string asEventName, string asStrArg, float afNumArg, Form akSender)
	int thread = afNumArg as int
	if thread != ActiveThread && FourThread.HasMetadata(thread, "4affinity")
		; Started from 4Stim's picker (OpenScenePickerWith): this mod didn't
		; get its thread ID back, so it takes it, and its companions, here.
		Actor player = Game.GetPlayer()
		Actor[] actors = FourThread.GetActors(thread)
		Actor[] companions
		int i = 0
		while actors && i < actors.Length
			if actors[i] && actors[i] != player
				if !companions
					companions = new Actor[1]
					companions[0] = actors[i]
				else
					companions.Add(actors[i])
				endif
			endif
			i += 1
		endwhile
		ActiveThread = thread
		ActiveCompanions = companions
		ActiveCompanion = None
		if companions
			ActiveCompanion = companions[0]
		endif
		ActiveClimaxes = new int[1]
		while companions && ActiveClimaxes.Length < companions.Length
			ActiveClimaxes.Add(0)
		endwhile
		CompanionClimaxes = 0
		Log("thread " + thread + " started from 4Stim's picker with " + NamesOf(companions))
	endif
	if thread == ActiveThread
		Log("thread " + thread + " started, scene " + FourThread.GetScene(thread))
	endif
EndFunction

Function OnActorOrgasm(string asEventName, string asSceneID, float afThreadID, Form akSender)
	if (afThreadID as int) != ActiveThread || !ActiveCompanions
		return
	endif
	int i = ActiveCompanions.Find(akSender as Actor)
	if i >= 0
		ActiveClimaxes[i] = ActiveClimaxes[i] + 1
		CompanionClimaxes += 1
	endif
EndFunction

Function OnThreadEnd(string asEventName, string asJson, float afThreadID, Form akSender)
	string[] metadata = FourJSON.GetMetadata(asJson)
	if !metadata || metadata.Find("4affinity") < 0
		return  ; not this mod's scene
	endif
	Actor[] actors = FourJSON.GetActors(asJson)
	Actor[] companions = ActiveCompanions
	if !companions && actors.Length > 1
		companions = new Actor[1]  ; after a load: the actor after the player
		companions[0] = actors[1]
	endif
	Log("thread " + (afThreadID as int) + " ended, " + NamesOf(companions) + " climaxed " + CompanionClimaxes + " times")
	; Each companion who climaxed gets the MCM's affinity reward.
	float reward = Setting(ID_AFFINITY_REWARD) as float
	int i = 0
	while reward > 0 && companions && i < companions.Length
		CompanionActorScript ca = companions[i] as CompanionActorScript
		if ca && ActiveClimaxes && i < ActiveClimaxes.Length && ActiveClimaxes[i] > 0
			ca.ModAffinity(reward)
		endif
		i += 1
	endwhile
	ActiveThread = -1
	ActiveCompanion = None
	ActiveCompanions = None
	ActiveClimaxes = None
	CompanionClimaxes = 0
EndFunction

; --- Testing -------------------------------------------------------------------

; The MCM's "Offer now" button, or the console:
;   cgf "FourAffinityQuest.TestOffer"
Function TestOffer() Global
	FourAffinityQuest main = Game.GetFormFromFile(0x800, "4Affinity.esp") as FourAffinityQuest
	Actor who = FollowersScript.GetScript().Companion.GetActorReference()
	if !main || !who
		Debug.Notification("4Affinity: no companion with you.")
		return
	endif
	if !main.IsAllowed(who)
		Debug.Notification("4Affinity: " + main.NameOf(who) + " is left out (MCM, Companions page).")
		return
	endif
	main.Offer(who, 1)
EndFunction

; --- Leaving companions out ---------------------------------------------------

; Not left out, and their list (Female / Male companions) switched on.
bool Function IsAllowed(Actor akWho)
	if !akWho || IsExcluded(akWho)
		return false
	endif
	if IsFemale(akWho)
		return Setting(ID_FEMALE, 1) == 1
	endif
	return Setting(ID_MALE, 1) == 1
EndFunction

bool Function IsFemale(Actor akWho)
	if FemaleOverrides && FemaleOverrides.Find(akWho) >= 0
		return true
	endif
	ActorBase base = akWho.GetLeveledActorBase()
	return base != None && base.GetSex() == 1
EndFunction

; The vanilla and DLC companions (references read from the masters), so the
; Companions page lists them before you've met them.
Function AddVanillaCompanions()
	AddCompanion(0x002F1F, "Fallout4.esm")      ; Piper
	AddCompanion(0x079305, "Fallout4.esm")      ; Cait
	AddCompanion(0x102249, "Fallout4.esm")      ; Curie
	AddCompanion(0x002F25, "Fallout4.esm")      ; Nick Valentine
	AddCompanion(0x02A8A7, "Fallout4.esm")      ; MacCready
	AddCompanion(0x01A4D7, "Fallout4.esm")      ; Preston Garvey
	AddCompanion(0x022615, "Fallout4.esm")      ; Hancock
	AddCompanion(0x050976, "Fallout4.esm")      ; Deacon
	AddCompanion(0x05DE4D, "Fallout4.esm")      ; Paladin Danse
	AddCompanion(0x03F2BB, "Fallout4.esm")      ; Strong
	AddCompanion(0x0E210A, "Fallout4.esm")      ; X6-88
	AddCompanion(0x01CA7D, "Fallout4.esm")      ; Codsworth
	AddCompanion(0x014602, "DLCCoast.esm")      ; Old Longfellow
	AddCompanion(0x00A5B1, "DLCNukaWorld.esm")  ; Gage
	Actor ada = AddCompanion(0x00FF12, "DLCRobot.esm")
	if ada
		; Ada's base is flagged male (a robot); she's listed as female, as she's voiced.
		if !FemaleOverrides
			FemaleOverrides = new Actor[1]
			FemaleOverrides[0] = ada
		elseif FemaleOverrides.Find(ada) < 0
			FemaleOverrides.Add(ada)
		endif
	endif
EndFunction

Actor Function AddCompanion(int aiRefID, string asPlugin)
	if !Game.IsPluginInstalled(asPlugin)
		return None
	endif
	Actor who = Game.GetFormFromFile(aiRefID, asPlugin) as Actor
	if who as CompanionActorScript
		RecordFor(who)
		return who
	endif
	return None
EndFunction

bool Function IsExcluded(Actor akWho)
	if !akWho || !Records
		return false
	endif
	int i = Records.FindStruct("Who", akWho)
	return i >= 0 && Records[i].Excluded
EndFunction

Function SetExcluded(Actor akWho, bool abExcluded)
	if !(akWho as CompanionActorScript)
		return
	endif
	int i = RecordFor(akWho)
	Records[i].Excluded = abExcluded
	if abExcluded
		Records[i].Pending = PENDING_NONE
	endif
	Log(akWho + " left out: " + abExcluded)
EndFunction

; The MCM's Companions page (MCM\Config\4Affinity\config.json).
;
; MCM reads and writes only Auto properties (its wiki: "ensure that they are
; declared as Auto Properties"), so the page's texts and switches are plain
; values: RefreshMCM fills them (on load, and when the page opens:
; OnMCMMenuOpen), and SyncFromMCM applies the switches you flipped
; (OnMCMSettingChange, and OnMCMMenuClose as a fallback).

string Property CurrentCompanionText = "Current companion: -" Auto Hidden
bool Property CurrentIncluded = false Auto Hidden
string Property ExcludedText = "Left out: nobody" Auto Hidden

; The lists: F1..F16 for female companions, M1..M16 for male, in the order
; 4Affinity met them. MCM pages can't list things themselves, so each row is
; a text and a switch bound to one of these.
string Property F1Text = "-" Auto Hidden
bool Property F1Included = false Auto Hidden
string Property F2Text = "-" Auto Hidden
bool Property F2Included = false Auto Hidden
string Property F3Text = "-" Auto Hidden
bool Property F3Included = false Auto Hidden
string Property F4Text = "-" Auto Hidden
bool Property F4Included = false Auto Hidden
string Property F5Text = "-" Auto Hidden
bool Property F5Included = false Auto Hidden
string Property F6Text = "-" Auto Hidden
bool Property F6Included = false Auto Hidden
string Property F7Text = "-" Auto Hidden
bool Property F7Included = false Auto Hidden
string Property F8Text = "-" Auto Hidden
bool Property F8Included = false Auto Hidden
string Property F9Text = "-" Auto Hidden
bool Property F9Included = false Auto Hidden
string Property F10Text = "-" Auto Hidden
bool Property F10Included = false Auto Hidden
string Property F11Text = "-" Auto Hidden
bool Property F11Included = false Auto Hidden
string Property F12Text = "-" Auto Hidden
bool Property F12Included = false Auto Hidden
string Property F13Text = "-" Auto Hidden
bool Property F13Included = false Auto Hidden
string Property F14Text = "-" Auto Hidden
bool Property F14Included = false Auto Hidden
string Property F15Text = "-" Auto Hidden
bool Property F15Included = false Auto Hidden
string Property F16Text = "-" Auto Hidden
bool Property F16Included = false Auto Hidden
string Property M1Text = "-" Auto Hidden
bool Property M1Included = false Auto Hidden
string Property M2Text = "-" Auto Hidden
bool Property M2Included = false Auto Hidden
string Property M3Text = "-" Auto Hidden
bool Property M3Included = false Auto Hidden
string Property M4Text = "-" Auto Hidden
bool Property M4Included = false Auto Hidden
string Property M5Text = "-" Auto Hidden
bool Property M5Included = false Auto Hidden
string Property M6Text = "-" Auto Hidden
bool Property M6Included = false Auto Hidden
string Property M7Text = "-" Auto Hidden
bool Property M7Included = false Auto Hidden
string Property M8Text = "-" Auto Hidden
bool Property M8Included = false Auto Hidden
string Property M9Text = "-" Auto Hidden
bool Property M9Included = false Auto Hidden
string Property M10Text = "-" Auto Hidden
bool Property M10Included = false Auto Hidden
string Property M11Text = "-" Auto Hidden
bool Property M11Included = false Auto Hidden
string Property M12Text = "-" Auto Hidden
bool Property M12Included = false Auto Hidden
string Property M13Text = "-" Auto Hidden
bool Property M13Included = false Auto Hidden
string Property M14Text = "-" Auto Hidden
bool Property M14Included = false Auto Hidden
string Property M15Text = "-" Auto Hidden
bool Property M15Included = false Auto Hidden
string Property M16Text = "-" Auto Hidden
bool Property M16Included = false Auto Hidden

string MOD_NAME = "4Affinity" const
Actor[] SlotActors       ; who each row showed when filled: F1..F16, then M1..M16
bool[] FilledIncluded    ; each row's switch when filled, to see which ones you flipped
bool FilledCurrent

Function RegisterForMCM()
	; MCM sends "OnMCMMenuOpen|<mod>" and "OnMCMMenuClose|<mod>" without arguments
	; (MCM_Menu.as SendExternalEvent); plain "OnMCMMenuOpen" is any mod's page.
	RegisterForExternalEvent("OnMCMMenuOpen|" + MOD_NAME, "OnMCMMenuOpen")
	RegisterForExternalEvent("OnMCMMenuClose|" + MOD_NAME, "OnMCMMenuClose")
	RegisterForExternalEvent("OnMCMSettingChange|" + MOD_NAME, "OnMCMSettingChange")
EndFunction

; MCM's events are Functions, as 4Stim's mod events (MCM.psc: OnMCMMenuOpen(string
; modName), OnMCMMenuClose(string modName), OnMCMSettingChange(string modName, string id)).
Function OnMCMMenuOpen(string asModName = "")
	RefreshMCM()
	RefreshMenu()
EndFunction

Function OnMCMSettingChange(string asModName, string asID)
	if SyncFromMCM()
		RefreshMCM()
		RefreshMenu()
	endif
EndFunction

Function OnMCMMenuClose(string asModName = "")
	if SyncFromMCM()
		RefreshMCM()
	endif
EndFunction

Function RefreshMenu()
	Var[] noArgs
	Utility.CallGlobalFunction("MCM", "RefreshMenu", noArgs)
EndFunction

; Fills the page's properties from the records.
Function RefreshMCM()
	Actor who = CurrentCompanion()
	if who
		CurrentCompanionText = "Current companion: " + RowText(who)
		CurrentIncluded = !IsExcluded(who)
	else
		CurrentCompanionText = "Current companion: none with the affinity system"
		CurrentIncluded = false
	endif
	FilledCurrent = CurrentIncluded

	SlotActors = new Actor[32]
	FilledIncluded = new bool[32]
	string names = ""
	int female = 0
	int male = 0
	int i = 0
	while Records && i < Records.Length
		Actor companion = Records[i].Who
		if companion
			if IsFemale(companion)
				if female < SLOTS
					SlotActors[female] = companion
					female += 1
				endif
			elseif male < SLOTS
				SlotActors[SLOTS + male] = companion
				male += 1
			endif
			if Records[i].Excluded
				if names != ""
					names += ", "
				endif
				names += NameOf(companion)
			endif
		endif
		i += 1
	endwhile
	if names == ""
		names = "nobody"
	endif
	ExcludedText = "Left out: " + names

	int row = 0
	while row < SlotActors.Length
		Actor rowActor = SlotActors[row]
		if rowActor
			FilledIncluded[row] = !IsExcluded(rowActor)
			SetRowText(row, RowText(rowActor))
		else
			FilledIncluded[row] = false
			SetRowText(row, "-")
		endif
		SetRowIncluded(row, FilledIncluded[row])
		row += 1
	endwhile
EndFunction

; Applies the switches flipped since RefreshMCM; true if any were.
bool Function SyncFromMCM()
	bool changed = false
	int row = 0
	while SlotActors && FilledIncluded && row < SlotActors.Length
		Actor companion = SlotActors[row]
		if companion
			bool included = RowIncluded(row)
			if included != FilledIncluded[row]
				SetExcluded(companion, !included)
				FilledIncluded[row] = included
				changed = true
			endif
		endif
		row += 1
	endwhile
	Actor who = CurrentCompanion()
	if who && CurrentIncluded != FilledCurrent
		SetExcluded(who, !CurrentIncluded)
		FilledCurrent = CurrentIncluded
		changed = true
	endif
	return changed
EndFunction

; The rows' properties, set and read by row number. Not SetPropertyValue /
; GetPropertyValue on self: those wait for a call to this same script, which
; can't run while this one does, and the script hung (Papyrus log: OnInit
; "Waiting on latent function" in SetPropertyValue("F1Text"), every later call
; queued behind it).
Function SetRowText(int aiRow, string asText)
	if aiRow == 0
		F1Text = asText
	elseif aiRow == 1
		F2Text = asText
	elseif aiRow == 2
		F3Text = asText
	elseif aiRow == 3
		F4Text = asText
	elseif aiRow == 4
		F5Text = asText
	elseif aiRow == 5
		F6Text = asText
	elseif aiRow == 6
		F7Text = asText
	elseif aiRow == 7
		F8Text = asText
	elseif aiRow == 8
		F9Text = asText
	elseif aiRow == 9
		F10Text = asText
	elseif aiRow == 10
		F11Text = asText
	elseif aiRow == 11
		F12Text = asText
	elseif aiRow == 12
		F13Text = asText
	elseif aiRow == 13
		F14Text = asText
	elseif aiRow == 14
		F15Text = asText
	elseif aiRow == 15
		F16Text = asText
	elseif aiRow == 16
		M1Text = asText
	elseif aiRow == 17
		M2Text = asText
	elseif aiRow == 18
		M3Text = asText
	elseif aiRow == 19
		M4Text = asText
	elseif aiRow == 20
		M5Text = asText
	elseif aiRow == 21
		M6Text = asText
	elseif aiRow == 22
		M7Text = asText
	elseif aiRow == 23
		M8Text = asText
	elseif aiRow == 24
		M9Text = asText
	elseif aiRow == 25
		M10Text = asText
	elseif aiRow == 26
		M11Text = asText
	elseif aiRow == 27
		M12Text = asText
	elseif aiRow == 28
		M13Text = asText
	elseif aiRow == 29
		M14Text = asText
	elseif aiRow == 30
		M15Text = asText
	elseif aiRow == 31
		M16Text = asText
	endif
EndFunction

Function SetRowIncluded(int aiRow, bool abIncluded)
	if aiRow == 0
		F1Included = abIncluded
	elseif aiRow == 1
		F2Included = abIncluded
	elseif aiRow == 2
		F3Included = abIncluded
	elseif aiRow == 3
		F4Included = abIncluded
	elseif aiRow == 4
		F5Included = abIncluded
	elseif aiRow == 5
		F6Included = abIncluded
	elseif aiRow == 6
		F7Included = abIncluded
	elseif aiRow == 7
		F8Included = abIncluded
	elseif aiRow == 8
		F9Included = abIncluded
	elseif aiRow == 9
		F10Included = abIncluded
	elseif aiRow == 10
		F11Included = abIncluded
	elseif aiRow == 11
		F12Included = abIncluded
	elseif aiRow == 12
		F13Included = abIncluded
	elseif aiRow == 13
		F14Included = abIncluded
	elseif aiRow == 14
		F15Included = abIncluded
	elseif aiRow == 15
		F16Included = abIncluded
	elseif aiRow == 16
		M1Included = abIncluded
	elseif aiRow == 17
		M2Included = abIncluded
	elseif aiRow == 18
		M3Included = abIncluded
	elseif aiRow == 19
		M4Included = abIncluded
	elseif aiRow == 20
		M5Included = abIncluded
	elseif aiRow == 21
		M6Included = abIncluded
	elseif aiRow == 22
		M7Included = abIncluded
	elseif aiRow == 23
		M8Included = abIncluded
	elseif aiRow == 24
		M9Included = abIncluded
	elseif aiRow == 25
		M10Included = abIncluded
	elseif aiRow == 26
		M11Included = abIncluded
	elseif aiRow == 27
		M12Included = abIncluded
	elseif aiRow == 28
		M13Included = abIncluded
	elseif aiRow == 29
		M14Included = abIncluded
	elseif aiRow == 30
		M15Included = abIncluded
	elseif aiRow == 31
		M16Included = abIncluded
	endif
EndFunction

bool Function RowIncluded(int aiRow)
	if aiRow == 0
		return F1Included
	elseif aiRow == 1
		return F2Included
	elseif aiRow == 2
		return F3Included
	elseif aiRow == 3
		return F4Included
	elseif aiRow == 4
		return F5Included
	elseif aiRow == 5
		return F6Included
	elseif aiRow == 6
		return F7Included
	elseif aiRow == 7
		return F8Included
	elseif aiRow == 8
		return F9Included
	elseif aiRow == 9
		return F10Included
	elseif aiRow == 10
		return F11Included
	elseif aiRow == 11
		return F12Included
	elseif aiRow == 12
		return F13Included
	elseif aiRow == 13
		return F14Included
	elseif aiRow == 14
		return F15Included
	elseif aiRow == 15
		return F16Included
	elseif aiRow == 16
		return M1Included
	elseif aiRow == 17
		return M2Included
	elseif aiRow == 18
		return M3Included
	elseif aiRow == 19
		return M4Included
	elseif aiRow == 20
		return M5Included
	elseif aiRow == 21
		return M6Included
	elseif aiRow == 22
		return M7Included
	elseif aiRow == 23
		return M8Included
	elseif aiRow == 24
		return M9Included
	elseif aiRow == 25
		return M10Included
	elseif aiRow == 26
		return M11Included
	elseif aiRow == 27
		return M12Included
	elseif aiRow == 28
		return M13Included
	elseif aiRow == 29
		return M14Included
	elseif aiRow == 30
		return M15Included
	elseif aiRow == 31
		return M16Included
	endif
	return false
EndFunction

; "F3" for row 2, "M1" for row 16.
string Function RowName(int aiRow)
	if aiRow < SLOTS
		return "F" + (aiRow + 1)
	endif
	return "M" + (aiRow - SLOTS + 1)
EndFunction

; "Piper: affinity 250 (25%), romanced"
string Function RowText(Actor akWho)
	CompanionActorScript ca = akWho as CompanionActorScript
	int affinity = AffinityOf(akWho) as int
	Records[RecordFor(akWho)].ShownAffinity = affinity
	string text = NameOf(akWho) + ": affinity " + affinity
	if CustomIndex(akWho) >= 0
		text += "/" + (FullOf(akWho) as int)
	endif
	text += " (" + (SleepChance(akWho) as int) + "%)"
	if Following && Following.Find(akWho) >= 0
		text += ", following"
	endif
	if IsRomanticOf(akWho)
		text += ", romanced"
	endif
	if ca.IsDead()
		text += ", dead"
	endif
	return text
EndFunction

; The MCM's "Include everyone again" button.
Function IncludeAll()
	int i = 0
	while Records && i < Records.Length
		Records[i].Excluded = false
		i += 1
	endwhile
	Log("everyone included again")
	RefreshMCM()
	RefreshMenu()
EndFunction

Actor Function CurrentCompanion()
	Actor who = FollowersScript.GetScript().Companion.GetActorReference()
	if who as CompanionActorScript
		return who
	endif
	if Following
		return Following[0]  ; several followers, none in the vanilla Companion slot
	endif
	return None
EndFunction

; The companion's name (F4SE's GetDisplayName: this script needs F4SE's script
; sources to compile, for it and RegisterForExternalEvent).
string Function NameOf(Actor akWho)
	string name = akWho.GetDisplayName()
	if name == ""
		return "your companion"
	endif
	return name
EndFunction

; --- Companions on their own affinity system ------------------------------------
;
; Some companion mods keep the vanilla CompanionActorScript only for the basics
; and run affinity themselves. Companion Ivy (read from its scripts): the
; vanilla script has no thresholds and MaxAffinity 0; her affinity is the
; global _ivy_Affinity (CompanionIvyProfanity mirrors its chat count into it:
; +1 a conversation, a sleep, a place she likes; messages at 5 ... 100
; "obsessed", 120 "adores you"), her romance _ivy_Affinity_LoveRelationShipEstablished
; (CompanionIvyScript.PlayerLovesIvy sets it, PlayerBreaksUpWithIvy clears it).

Function AddKnownCustomAffinities()
	string ivy = "CompanionIvy.esm"
	if Game.IsPluginInstalled(ivy)
		RegisterCustomAffinity(Game.GetFormFromFile(0x000803, ivy) as ActorBase, Game.GetFormFromFile(0x00E7C4, ivy) as GlobalVariable, 100.0, Game.GetFormFromFile(0x017C76, ivy) as GlobalVariable)
	endif
EndFunction

; For other mods: a companion whose affinity and romance live in globals.
;   (Game.GetFormFromFile(0x800, "4Affinity.esp") as FourAffinityQuest).RegisterCustomAffinity(myCompanion, myAffinityGlobal, 100.0, myRomanceGlobal)
Function RegisterCustomAffinity(ActorBase akWho, GlobalVariable akAffinity, float afFull, GlobalVariable akRomance)
	if !akWho || !akAffinity
		return
	endif
	CustomAffinity entry = new CustomAffinity
	entry.Who = akWho
	entry.Affinity = akAffinity
	entry.Full = afFull
	entry.Romance = akRomance
	int i = -1
	if CustomAffinities
		i = CustomAffinities.FindStruct("Who", akWho)
	endif
	if i >= 0
		CustomAffinities[i] = entry
	elseif !CustomAffinities
		CustomAffinities = new CustomAffinity[1]
		CustomAffinities[0] = entry
	else
		CustomAffinities.Add(entry)
	endif
EndFunction

int Function CustomIndex(Actor akWho)
	if !CustomAffinities || !akWho
		return -1
	endif
	int i = CustomAffinities.FindStruct("Who", akWho.GetActorBase())
	if i < 0
		i = CustomAffinities.FindStruct("Who", akWho.GetLeveledActorBase())
	endif
	return i
EndFunction

; Records made before 4Affinity read a companion's own system took the dormant
; vanilla values: take theirs once, so nothing already reached fires.
Function SyncCustomRecords()
	int i = 0
	while Records && i < Records.Length
		if !Records[i].CustomSynced
			SnapshotCustom(Records[i])
		endif
		i += 1
	endwhile
EndFunction

Function SnapshotCustom(CompanionRecord akRec)
	int custom = CustomIndex(akRec.Who)
	if custom < 0
		return
	endif
	akRec.CustomSynced = true
	akRec.Romantic = IsRomanticOf(akRec.Who)
	akRec.OfferedTier = 0.0
	if AffinityOf(akRec.Who) >= CustomAffinities[custom].Full
		akRec.OfferedTier = CustomAffinities[custom].Full  ; reached before 4Affinity watched them
	endif
EndFunction

float Function AffinityOf(Actor akWho)
	int i = CustomIndex(akWho)
	if i >= 0
		return CustomAffinities[i].Affinity.GetValue()
	endif
	return akWho.GetValue(FollowersScript.GetScript().CA_Affinity)
EndFunction

float Function FullOf(Actor akWho)
	int i = CustomIndex(akWho)
	if i >= 0
		return CustomAffinities[i].Full
	endif
	CompanionActorScript ca = akWho as CompanionActorScript
	if ca
		return InfatuationValue(ca)
	endif
	return 1000.0
EndFunction

bool Function IsRomanticOf(Actor akWho)
	int i = CustomIndex(akWho)
	if i >= 0
		return CustomAffinities[i].Romance != None && CustomAffinities[i].Romance.GetValue() == 1
	endif
	CompanionActorScript ca = akWho as CompanionActorScript
	return ca != None && ca.IsRomantic()
EndFunction

; --- Personal quests -----------------------------------------------------------

; The vanilla personal quests an affinity talk starts (read from Fallout4.esm:
; each companion's COM quest starts them). Far Harbor's Longfellow's cabin
; quest comes from DLC03MQ02 instead, so it isn't one.
Function AddVanillaPersonalQuests()
	AddPersonalQuest(0x079249, 0x1666C5)  ; Cait: COMCaitQuest (Benign Intervention)
	AddPersonalQuest(0x027686, 0x16454E)  ; Curie: COMCurieQuest (Emergent Behavior)
	AddPersonalQuest(0x02740E, 0x027411)  ; MacCready: COMMacCreadyQuest (Long Road Ahead)
	AddPersonalQuest(0x002F24, 0x0229FE)  ; Nick Valentine: MS07c (Long Time Coming)
EndFunction

Function AddPersonalQuest(int aiActorID, int aiQuestID)
	RegisterPersonalQuest(Game.GetFormFromFile(aiActorID, "Fallout4.esm") as ActorBase, Game.GetFormFromFile(aiQuestID, "Fallout4.esm") as Quest)
EndFunction

; For other mods: a companion's quest started by an affinity talk. 4Affinity
; offers nothing after the talk while it runs, and offers once it's completed.
;   (Game.GetFormFromFile(0x800, "4Affinity.esp") as FourAffinityQuest).RegisterPersonalQuest(myCompanion, myQuest)
Function RegisterPersonalQuest(ActorBase akWho, Quest akQuest)
	if !akWho || !akQuest
		return
	endif
	int i = -1
	if PersonalQuests
		i = PersonalQuests.FindStruct("Who", akWho)
	endif
	if i >= 0
		PersonalQuests[i].Personal = akQuest
		return
	endif
	PersonalQuest entry = new PersonalQuest
	entry.Who = akWho
	entry.Personal = akQuest
	if !PersonalQuests
		PersonalQuests = new PersonalQuest[1]
		PersonalQuests[0] = entry
	else
		PersonalQuests.Add(entry)
	endif
EndFunction

Quest Function PersonalQuestOf(Actor akWho)
	if !PersonalQuests
		return None
	endif
	int i = PersonalQuests.FindStruct("Who", akWho.GetActorBase())
	if i < 0
		return None
	endif
	return PersonalQuests[i].Personal
EndFunction

; --- Helpers -------------------------------------------------------------------

int Function RecordFor(Actor akWho)
	int i = -1
	if Records
		i = Records.FindStruct("Who", akWho)
	endif
	if i < 0
		; First time seen (or the mod was installed mid-game): take what's
		; already there as done, so nothing is offered for the past.
		CompanionActorScript ca = akWho as CompanionActorScript
		FollowersScript followers = FollowersScript.GetScript()
		CompanionRecord rec = new CompanionRecord
		rec.Who = akWho
		rec.Romantic = IsRomanticOf(akWho)
		rec.OfferedTier = akWho.GetValue(followers.CA_HighestThreshold)
		SnapshotCustom(rec)
		rec.SawTalk = akWho.GetValue(followers.CA_WantsToTalk) > 0
		Quest personal = PersonalQuestOf(akWho)
		rec.QuestDone = personal != None && personal.IsCompleted()
		; The calls above let other threads run (OnInit and OnPlayerLoadGame can
		; both be in Setup): look again before adding, or the companion is listed twice.
		if Records
			i = Records.FindStruct("Who", akWho)
			if i >= 0
				return i
			endif
		endif
		if !Records
			Records = new CompanionRecord[1]
			Records[0] = rec
		else
			Records.Add(rec)
		endif
		i = Records.Length - 1
	endif
	return i
EndFunction

; Removes records listed twice (from before RecordFor looked again).
Function RemoveDuplicateRecords()
	int i = 0
	while Records && i < Records.Length
		Actor who = Records[i].Who
		if who && Records.FindStruct("Who", who) < i
			Records.Remove(i)
		else
			i += 1
		endif
	endwhile
EndFunction

int Function Setting(int aiFormID, int aiDefault = 0)
	GlobalVariable setting = Game.GetFormFromFile(aiFormID, PLUGIN) as GlobalVariable
	if !setting
		return aiDefault
	endif
	return setting.GetValue() as int
EndFunction

float Function Max(float a, float b)
	if a > b
		return a
	endif
	return b
EndFunction

Function Log(string asText)
	Debug.Trace("[4Affinity] " + asText)
EndFunction
