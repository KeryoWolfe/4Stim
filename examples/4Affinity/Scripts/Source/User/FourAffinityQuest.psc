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
int ID_WHO = 0x807 const              ; 0 everyone, 1 female companions only, 2 male only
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
float SLEEP_DELAY = 2.0 const  ; seconds after waking, for the sleep menu and fade to clear
float POLL_IDLE = 5.0 const   ; a companion with the player, nothing happening
float POLL_WATCH = 1.0 const  ; in a conversation, or an offer waiting
int QUIET_TICKS = 2 const     ; seconds out of dialogue before an offer shows
float MAX_DISTANCE = 2000.0 const

CompanionRecord[] Records
Actor[] FemaleOverrides  ; listed as female though their base isn't (Ada, a robot)
PersonalQuest[] PersonalQuests
Actor Watched
Actor SleepCompanion
int Quiet = 0

int ActiveThread = -1
Actor ActiveCompanion
int CompanionClimaxes = 0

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
	SleepCompanion = None
	AddVanillaPersonalQuests()
	AddVanillaCompanions()
	Watch(FollowersScript.GetScript().Companion.GetActorReference())
	Log("ready, watching " + Watched)
EndFunction

; --- Which companion -----------------------------------------------------------

Event FollowersScript.CompanionChange(FollowersScript akSender, Var[] akArgs)
	Actor who = akArgs[0] as Actor
	bool isNowCompanion = akArgs[1] as bool
	if isNowCompanion
		Watch(who)
	elseif who == Watched
		Watch(None)
	endif
EndEvent

Function Watch(Actor akWho)
	if Watched && Watched != akWho
		UnregisterForRemoteEvent(Watched, "OnPlayerDialogueTarget")
	endif
	Watched = None
	Quiet = 0
	if !(akWho as CompanionActorScript)  ; Dogmeat, a modded follower without affinity
		CancelTimer(TIMER_POLL)
		return
	endif
	Watched = akWho
	RecordFor(akWho)
	RegisterForRemoteEvent(akWho, "OnPlayerDialogueTarget")
	StartTimer(POLL_IDLE, TIMER_POLL)
EndFunction

; The player started talking to the companion: check every second until it's over.
Event ObjectReference.OnPlayerDialogueTarget(ObjectReference akSender)
	if akSender == Watched
		Quiet = 0
		StartTimer(POLL_WATCH, TIMER_POLL)
	endif
EndEvent

; --- Watching the affinity values ----------------------------------------------

Event OnTimer(int aiTimerID)
	if aiTimerID == TIMER_POLL && Watched
		StartTimer(Check(), TIMER_POLL)
	elseif aiTimerID == TIMER_SLEEP
		AfterSleep()
	endif
EndEvent

; --- After sleeping ------------------------------------------------------------

Event OnPlayerSleepStop(bool abInterrupted, ObjectReference akBed)
	if abInterrupted || !Watched
		return
	endif
	CompanionActorScript ca = Watched as CompanionActorScript
	int mode = Setting(ID_SLEEP_MODE)
	if !ca || mode == 0 || (mode == 2 && !ca.IsRomantic()) || !IsAllowed(Watched)
		return
	endif
	float chance = SleepChance(ca)
	float roll = Utility.RandomFloat(0.0, 100.0)
	Log("slept, " + Watched + " affinity " + Watched.GetValue(FollowersScript.GetScript().CA_Affinity) + " = " + chance + "% chance, rolled " + roll)
	if roll < chance
		SleepCompanion = Watched
		StartTimer(SLEEP_DELAY, TIMER_SLEEP)
	endif
EndEvent

Function AfterSleep()
	Actor who = SleepCompanion
	SleepCompanion = None
	if !who || who != Watched
		return
	endif
	if InDialogue(who) || !CanStart(who)
		Log("after sleeping: " + who + " can't start now (combat, too far, unloaded or in a scene)")
		return
	endif
	StartScene(who, "sleep")
EndFunction

; Affinity as a percentage of Infatuation (CA_T1_Infatuation, 1000 in vanilla),
; 0 to 100: 250 affinity is 25, Infatuation or more is 100.
float Function SleepChance(CompanionActorScript ca)
	float full = ca.InfatuationThreshold.GetValue()
	if full <= 0
		return 0.0
	endif
	float chance = ca.GetValue(FollowersScript.GetScript().CA_Affinity) / full * 100.0
	if chance < 0
		return 0.0
	elseif chance > 100
		return 100.0
	endif
	return chance
EndFunction

; One look at the companion; returns when to look again.
float Function Check()
	Actor who = Watched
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
		Quiet = 0
		return POLL_WATCH
	endif
	Quiet += 1

	; Romance: RomanceSuccess() sets CA_IsRomantic to 1 once the charisma check passes.
	bool romantic = ca.IsRomantic()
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
		if rec.Pending == PENDING_NONE && WantsQuestOffer(romantic)
			rec.Pending = PENDING_QUEST
			Log(who + " personal quest " + personal + " completed")
		endif
	endif

	; Thresholds: CA_HighestThreshold rises when a major threshold is reached, and
	; CA_WantsToTalk goes back to 0 when its talk has played (FinishedScene...).
	float highest = who.GetValue(followers.CA_HighestThreshold)
	if rec.Pending == PENDING_NONE && highest > rec.OfferedTier && rec.SawTalk && wantsToTalk == 0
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
		return POLL_IDLE
	endif
	if Quiet < QUIET_TICKS || !CanStart(who)
		return POLL_WATCH
	endif
	int kind = rec.Pending
	rec.Pending = PENDING_NONE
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
	float required = ca.InfatuationThreshold.GetValue()
	if mode == 1
		required = AdmirationValue(ca)
	endif
	return afHighest >= required
EndFunction

; Admiration is the major threshold just below Infatuation (CA_T2_Admiration in
; the vanilla companions); read from the companion's own ThresholdData_Array.
float Function AdmirationValue(CompanionActorScript ca)
	float top = ca.InfatuationThreshold.GetValue()
	float best = top
	bool found = false
	int i = 0
	while i < ca.ThresholdData_Array.Length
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
	return best
EndFunction

bool Function InDialogue(Actor akWho)
	Actor player = Game.GetPlayer()
	return akWho.IsTalking() || akWho.GetDialogueTarget() == player || player.GetDialogueTarget() == akWho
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
	Actor[] actors = new Actor[2]
	actors[0] = Game.GetPlayer()
	actors[1] = akWho
	int builder = FourThreadBuilder.Create(actors)
	if builder < 0
		Debug.Notification("4Stim can't start a scene with your companion.")
		Log(akWho + " not eligible (4Stim.log says why)")
		return -1
	endif
	FourThreadBuilder.SetMetadataCSV(builder, "4affinity," + asKind)
	int thread = FourThreadBuilder.Start(builder)
	if thread < 0
		Debug.Notification("4Stim couldn't start the scene.")
		Log("Start failed for " + akWho)
		return -1
	endif
	ActiveThread = thread
	ActiveCompanion = akWho
	CompanionClimaxes = 0
	Log("thread " + thread + " starting with " + akWho + " (" + asKind + ")")
	return thread
EndFunction

; --- 4Stim's mod events (Functions, not Events: docs/API.md) ------------------

Function OnThreadStart(string asEventName, string asStrArg, float afNumArg, Form akSender)
	int thread = afNumArg as int
	if thread == ActiveThread
		Log("thread " + thread + " started, scene " + FourThread.GetScene(thread))
	endif
EndFunction

Function OnActorOrgasm(string asEventName, string asSceneID, float afThreadID, Form akSender)
	if (afThreadID as int) == ActiveThread && akSender == ActiveCompanion
		CompanionClimaxes += 1
	endif
EndFunction

Function OnThreadEnd(string asEventName, string asJson, float afThreadID, Form akSender)
	string[] metadata = FourJSON.GetMetadata(asJson)
	if !metadata || metadata.Find("4affinity") < 0
		return  ; not this mod's scene
	endif
	Actor[] actors = FourJSON.GetActors(asJson)
	Actor who = ActiveCompanion
	if !who && actors.Length > 1
		who = actors[1]
	endif
	Log("thread " + (afThreadID as int) + " ended, " + who + " climaxed " + CompanionClimaxes + " times")
	float reward = Setting(ID_AFFINITY_REWARD) as float
	CompanionActorScript ca = who as CompanionActorScript
	if ca && reward > 0 && CompanionClimaxes > 0
		ca.ModAffinity(reward)
	endif
	ActiveThread = -1
	ActiveCompanion = None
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

; Not left out, and passing the female/male only setting.
bool Function IsAllowed(Actor akWho)
	if !akWho || IsExcluded(akWho)
		return false
	endif
	int who = Setting(ID_WHO)
	if who == 1
		return IsFemale(akWho)
	elseif who == 2
		return !IsFemale(akWho)
	endif
	return true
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

; The MCM's Companions page (MCM\Config\4Affinity\config.json). MCM reads
; these when the page opens, so they're about whoever is your companion then.

; "Current companion: Piper, affinity 250 (25%)"
string Property CurrentCompanionText
	string Function Get()
		Actor who = CurrentCompanion()
		if !who
			return "Current companion: none with the affinity system"
		endif
		CompanionActorScript ca = who as CompanionActorScript
		int affinity = who.GetValue(FollowersScript.GetScript().CA_Affinity) as int
		return "Current companion: " + NameOf(who) + ", affinity " + affinity + " (" + (SleepChance(ca) as int) + "%)"
	EndFunction
EndProperty

; The switch: on = included.
bool Property CurrentIncluded
	bool Function Get()
		Actor who = CurrentCompanion()
		return who != None && !IsExcluded(who)  ; the switch: their own choice, not the female/male setting
	EndFunction
	Function Set(bool abIncluded)
		Actor who = CurrentCompanion()
		if who
			SetExcluded(who, !abIncluded)
		endif
	EndFunction
EndProperty

; "Left out: Cait, Danse"
string Property ExcludedText
	string Function Get()
		string names = ""
		int i = 0
		while Records && i < Records.Length
			if Records[i].Excluded && Records[i].Who
				if names != ""
					names += ", "
				endif
				names += NameOf(Records[i].Who)
			endif
			i += 1
		endwhile
		if names == ""
			return "Left out: nobody"
		endif
		return "Left out: " + names
	EndFunction
EndProperty

; The MCM's "Include everyone again" button.
Function IncludeAll()
	int i = 0
	while Records && i < Records.Length
		Records[i].Excluded = false
		i += 1
	endwhile
	Log("everyone included again")
	Var[] noArgs
	Utility.CallGlobalFunction("MCM", "RefreshMenu", noArgs)
EndFunction

; The lists: F1..F16 for female companions, M1..M16 for male, in the order
; 4Affinity met them. MCM reads a property per row (F3Text, F3Included), as
; its pages can't list things themselves.

; The record of the aiSlot-th (from 1) female or male companion, or -1.
int Function SlotRecord(bool abFemale, int aiSlot)
	int seen = 0
	int i = 0
	while Records && i < Records.Length
		Actor who = Records[i].Who
		if who && IsFemale(who) == abFemale
			seen += 1
			if seen == aiSlot
				return i
			endif
		endif
		i += 1
	endwhile
	return -1
EndFunction

; "Piper: affinity 250 (25%), romanced" or "-" for an empty row.
string Function SlotText(bool abFemale, int aiSlot)
	int i = SlotRecord(abFemale, aiSlot)
	if i < 0
		return "-"
	endif
	Actor who = Records[i].Who
	CompanionActorScript ca = who as CompanionActorScript
	string text = NameOf(who) + ": affinity " + (who.GetValue(FollowersScript.GetScript().CA_Affinity) as int) + " (" + (SleepChance(ca) as int) + "%)"
	if ca.IsRomantic()
		text += ", romanced"
	endif
	if ca.IsDead()
		text += ", dead"
	endif
	return text
EndFunction

bool Function SlotIncluded(bool abFemale, int aiSlot)
	int i = SlotRecord(abFemale, aiSlot)
	return i >= 0 && !Records[i].Excluded
EndFunction

Function SetSlotIncluded(bool abFemale, int aiSlot, bool abIncluded)
	int i = SlotRecord(abFemale, aiSlot)
	if i >= 0
		SetExcluded(Records[i].Who, !abIncluded)
	endif
EndFunction

string Property F1Text
	string Function Get()
		return SlotText(true, 1)
	EndFunction
EndProperty
bool Property F1Included
	bool Function Get()
		return SlotIncluded(true, 1)
	EndFunction
	Function Set(bool abValue)
		SetSlotIncluded(true, 1, abValue)
	EndFunction
EndProperty
string Property F2Text
	string Function Get()
		return SlotText(true, 2)
	EndFunction
EndProperty
bool Property F2Included
	bool Function Get()
		return SlotIncluded(true, 2)
	EndFunction
	Function Set(bool abValue)
		SetSlotIncluded(true, 2, abValue)
	EndFunction
EndProperty
string Property F3Text
	string Function Get()
		return SlotText(true, 3)
	EndFunction
EndProperty
bool Property F3Included
	bool Function Get()
		return SlotIncluded(true, 3)
	EndFunction
	Function Set(bool abValue)
		SetSlotIncluded(true, 3, abValue)
	EndFunction
EndProperty
string Property F4Text
	string Function Get()
		return SlotText(true, 4)
	EndFunction
EndProperty
bool Property F4Included
	bool Function Get()
		return SlotIncluded(true, 4)
	EndFunction
	Function Set(bool abValue)
		SetSlotIncluded(true, 4, abValue)
	EndFunction
EndProperty
string Property F5Text
	string Function Get()
		return SlotText(true, 5)
	EndFunction
EndProperty
bool Property F5Included
	bool Function Get()
		return SlotIncluded(true, 5)
	EndFunction
	Function Set(bool abValue)
		SetSlotIncluded(true, 5, abValue)
	EndFunction
EndProperty
string Property F6Text
	string Function Get()
		return SlotText(true, 6)
	EndFunction
EndProperty
bool Property F6Included
	bool Function Get()
		return SlotIncluded(true, 6)
	EndFunction
	Function Set(bool abValue)
		SetSlotIncluded(true, 6, abValue)
	EndFunction
EndProperty
string Property F7Text
	string Function Get()
		return SlotText(true, 7)
	EndFunction
EndProperty
bool Property F7Included
	bool Function Get()
		return SlotIncluded(true, 7)
	EndFunction
	Function Set(bool abValue)
		SetSlotIncluded(true, 7, abValue)
	EndFunction
EndProperty
string Property F8Text
	string Function Get()
		return SlotText(true, 8)
	EndFunction
EndProperty
bool Property F8Included
	bool Function Get()
		return SlotIncluded(true, 8)
	EndFunction
	Function Set(bool abValue)
		SetSlotIncluded(true, 8, abValue)
	EndFunction
EndProperty
string Property F9Text
	string Function Get()
		return SlotText(true, 9)
	EndFunction
EndProperty
bool Property F9Included
	bool Function Get()
		return SlotIncluded(true, 9)
	EndFunction
	Function Set(bool abValue)
		SetSlotIncluded(true, 9, abValue)
	EndFunction
EndProperty
string Property F10Text
	string Function Get()
		return SlotText(true, 10)
	EndFunction
EndProperty
bool Property F10Included
	bool Function Get()
		return SlotIncluded(true, 10)
	EndFunction
	Function Set(bool abValue)
		SetSlotIncluded(true, 10, abValue)
	EndFunction
EndProperty
string Property F11Text
	string Function Get()
		return SlotText(true, 11)
	EndFunction
EndProperty
bool Property F11Included
	bool Function Get()
		return SlotIncluded(true, 11)
	EndFunction
	Function Set(bool abValue)
		SetSlotIncluded(true, 11, abValue)
	EndFunction
EndProperty
string Property F12Text
	string Function Get()
		return SlotText(true, 12)
	EndFunction
EndProperty
bool Property F12Included
	bool Function Get()
		return SlotIncluded(true, 12)
	EndFunction
	Function Set(bool abValue)
		SetSlotIncluded(true, 12, abValue)
	EndFunction
EndProperty
string Property F13Text
	string Function Get()
		return SlotText(true, 13)
	EndFunction
EndProperty
bool Property F13Included
	bool Function Get()
		return SlotIncluded(true, 13)
	EndFunction
	Function Set(bool abValue)
		SetSlotIncluded(true, 13, abValue)
	EndFunction
EndProperty
string Property F14Text
	string Function Get()
		return SlotText(true, 14)
	EndFunction
EndProperty
bool Property F14Included
	bool Function Get()
		return SlotIncluded(true, 14)
	EndFunction
	Function Set(bool abValue)
		SetSlotIncluded(true, 14, abValue)
	EndFunction
EndProperty
string Property F15Text
	string Function Get()
		return SlotText(true, 15)
	EndFunction
EndProperty
bool Property F15Included
	bool Function Get()
		return SlotIncluded(true, 15)
	EndFunction
	Function Set(bool abValue)
		SetSlotIncluded(true, 15, abValue)
	EndFunction
EndProperty
string Property F16Text
	string Function Get()
		return SlotText(true, 16)
	EndFunction
EndProperty
bool Property F16Included
	bool Function Get()
		return SlotIncluded(true, 16)
	EndFunction
	Function Set(bool abValue)
		SetSlotIncluded(true, 16, abValue)
	EndFunction
EndProperty
string Property M1Text
	string Function Get()
		return SlotText(false, 1)
	EndFunction
EndProperty
bool Property M1Included
	bool Function Get()
		return SlotIncluded(false, 1)
	EndFunction
	Function Set(bool abValue)
		SetSlotIncluded(false, 1, abValue)
	EndFunction
EndProperty
string Property M2Text
	string Function Get()
		return SlotText(false, 2)
	EndFunction
EndProperty
bool Property M2Included
	bool Function Get()
		return SlotIncluded(false, 2)
	EndFunction
	Function Set(bool abValue)
		SetSlotIncluded(false, 2, abValue)
	EndFunction
EndProperty
string Property M3Text
	string Function Get()
		return SlotText(false, 3)
	EndFunction
EndProperty
bool Property M3Included
	bool Function Get()
		return SlotIncluded(false, 3)
	EndFunction
	Function Set(bool abValue)
		SetSlotIncluded(false, 3, abValue)
	EndFunction
EndProperty
string Property M4Text
	string Function Get()
		return SlotText(false, 4)
	EndFunction
EndProperty
bool Property M4Included
	bool Function Get()
		return SlotIncluded(false, 4)
	EndFunction
	Function Set(bool abValue)
		SetSlotIncluded(false, 4, abValue)
	EndFunction
EndProperty
string Property M5Text
	string Function Get()
		return SlotText(false, 5)
	EndFunction
EndProperty
bool Property M5Included
	bool Function Get()
		return SlotIncluded(false, 5)
	EndFunction
	Function Set(bool abValue)
		SetSlotIncluded(false, 5, abValue)
	EndFunction
EndProperty
string Property M6Text
	string Function Get()
		return SlotText(false, 6)
	EndFunction
EndProperty
bool Property M6Included
	bool Function Get()
		return SlotIncluded(false, 6)
	EndFunction
	Function Set(bool abValue)
		SetSlotIncluded(false, 6, abValue)
	EndFunction
EndProperty
string Property M7Text
	string Function Get()
		return SlotText(false, 7)
	EndFunction
EndProperty
bool Property M7Included
	bool Function Get()
		return SlotIncluded(false, 7)
	EndFunction
	Function Set(bool abValue)
		SetSlotIncluded(false, 7, abValue)
	EndFunction
EndProperty
string Property M8Text
	string Function Get()
		return SlotText(false, 8)
	EndFunction
EndProperty
bool Property M8Included
	bool Function Get()
		return SlotIncluded(false, 8)
	EndFunction
	Function Set(bool abValue)
		SetSlotIncluded(false, 8, abValue)
	EndFunction
EndProperty
string Property M9Text
	string Function Get()
		return SlotText(false, 9)
	EndFunction
EndProperty
bool Property M9Included
	bool Function Get()
		return SlotIncluded(false, 9)
	EndFunction
	Function Set(bool abValue)
		SetSlotIncluded(false, 9, abValue)
	EndFunction
EndProperty
string Property M10Text
	string Function Get()
		return SlotText(false, 10)
	EndFunction
EndProperty
bool Property M10Included
	bool Function Get()
		return SlotIncluded(false, 10)
	EndFunction
	Function Set(bool abValue)
		SetSlotIncluded(false, 10, abValue)
	EndFunction
EndProperty
string Property M11Text
	string Function Get()
		return SlotText(false, 11)
	EndFunction
EndProperty
bool Property M11Included
	bool Function Get()
		return SlotIncluded(false, 11)
	EndFunction
	Function Set(bool abValue)
		SetSlotIncluded(false, 11, abValue)
	EndFunction
EndProperty
string Property M12Text
	string Function Get()
		return SlotText(false, 12)
	EndFunction
EndProperty
bool Property M12Included
	bool Function Get()
		return SlotIncluded(false, 12)
	EndFunction
	Function Set(bool abValue)
		SetSlotIncluded(false, 12, abValue)
	EndFunction
EndProperty
string Property M13Text
	string Function Get()
		return SlotText(false, 13)
	EndFunction
EndProperty
bool Property M13Included
	bool Function Get()
		return SlotIncluded(false, 13)
	EndFunction
	Function Set(bool abValue)
		SetSlotIncluded(false, 13, abValue)
	EndFunction
EndProperty
string Property M14Text
	string Function Get()
		return SlotText(false, 14)
	EndFunction
EndProperty
bool Property M14Included
	bool Function Get()
		return SlotIncluded(false, 14)
	EndFunction
	Function Set(bool abValue)
		SetSlotIncluded(false, 14, abValue)
	EndFunction
EndProperty
string Property M15Text
	string Function Get()
		return SlotText(false, 15)
	EndFunction
EndProperty
bool Property M15Included
	bool Function Get()
		return SlotIncluded(false, 15)
	EndFunction
	Function Set(bool abValue)
		SetSlotIncluded(false, 15, abValue)
	EndFunction
EndProperty
string Property M16Text
	string Function Get()
		return SlotText(false, 16)
	EndFunction
EndProperty
bool Property M16Included
	bool Function Get()
		return SlotIncluded(false, 16)
	EndFunction
	Function Set(bool abValue)
		SetSlotIncluded(false, 16, abValue)
	EndFunction
EndProperty

Actor Function CurrentCompanion()
	Actor who = FollowersScript.GetScript().Companion.GetActorReference()
	if who as CompanionActorScript
		return who
	endif
	return None
EndFunction

; The companion's name. GetDisplayName is F4SE's (which 4Stim needs anyway);
; called by name so this script compiles without F4SE's script sources.
string Function NameOf(Actor akWho)
	Var[] noArgs
	string name = akWho.CallFunction("GetDisplayName", noArgs) as string
	if name == ""
		return "your companion"
	endif
	return name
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
		rec.Romantic = ca.IsRomantic()
		rec.OfferedTier = akWho.GetValue(followers.CA_HighestThreshold)
		rec.SawTalk = akWho.GetValue(followers.CA_WantsToTalk) > 0
		Quest personal = PersonalQuestOf(akWho)
		rec.QuestDone = personal != None && personal.IsCompleted()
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

int Function Setting(int aiFormID)
	GlobalVariable setting = Game.GetFormFromFile(aiFormID, PLUGIN) as GlobalVariable
	if !setting
		return 0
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
