Scriptname FourStimUndress Hidden

; Undressing for 4Stim scenes (docs\UNDRESS.md). The plugin decides when and
; what (it finds what each actor wears in which slots); these take the
; clothes off and put them back on. Vanilla Papyrus only.

; Takes the items aiItemIDs off aiActorID, afDelay seconds apart (0: all at
; once).
Function Strip(int aiActorID, int[] aiItemIDs, float afDelay = 0.0) Global
	Actor akActor = Game.GetForm(aiActorID) as Actor
	if akActor == None || aiItemIDs == None
		return
	endif
	; NPCs: kept from putting it back on themselves (Fallout 4's NPCs re-equip
	; their outfit), until Redress equips it. The player can't be kept from
	; it this way without locking the item for them, and doesn't re-equip.
	bool bKeepOff = akActor != Game.GetPlayer()
	int i = 0
	while i < aiItemIDs.Length
		Form akItem = Game.GetForm(aiItemIDs[i])
		if akItem && akActor.IsEquipped(akItem)
			if i > 0 && afDelay > 0.0
				Utility.Wait(afDelay)
			endif
			akActor.UnequipItem(akItem, bKeepOff, true)
		endif
		i += 1
	endwhile
	FourStim.HeelsChanged(aiActorID)  ; shoes may have come off (High Heels System)
EndFunction

; Puts the items aiItemIDs back on aiActorID, if they still have them,
; afDelay seconds apart. Redress animations (after a scene, NPCs): item i
; belongs to animation aiGroupOf[i] (-1 = none); each animation (an Idle,
; aiAnimIdles) plays in turn, its items go on afAnimDressAt seconds in, and
; it runs afAnimLengths seconds in all. Items without one go on last.
Function Redress(int aiActorID, int[] aiItemIDs, float afDelay = 0.0, int[] aiGroupOf = None, int[] aiAnimIdles = None, float[] afAnimLengths = None, float[] afAnimDressAt = None) Global
	Actor akActor = Game.GetForm(aiActorID) as Actor
	if akActor == None || aiItemIDs == None
		return
	endif
	bool bAnimated = false
	if aiAnimIdles && aiAnimIdles.Length > 0 && aiGroupOf && aiGroupOf.Length == aiItemIDs.Length
		Utility.Wait(1.5)  ; let the scene end and the actor be let go first
		int g = 0
		while g < aiAnimIdles.Length
			Idle akIdle = Game.GetForm(aiAnimIdles[g]) as Idle
			bool bPlayed = akIdle && akActor.Is3DLoaded() && !akActor.IsDead() && akActor.PlayIdle(akIdle)
			if bPlayed
				bAnimated = true
				Utility.Wait(afAnimDressAt[g])
			endif
			int j = 0
			while j < aiItemIDs.Length
				if aiGroupOf[j] == g
					DressIn(akActor, aiItemIDs[j])
				endif
				j += 1
			endwhile
			if bPlayed && afAnimLengths[g] > afAnimDressAt[g]
				Utility.Wait(afAnimLengths[g] - afAnimDressAt[g])
			endif
			g += 1
		endwhile
		if bAnimated
			Idle akStop = Game.GetFormFromFile(0x000E9855, "Fallout4.esm") as Idle  ; IdleStop
			if akStop
				akActor.PlayIdle(akStop)
			endif
		endif
	endif
	int i = 0
	int n = 0
	while i < aiItemIDs.Length
		if !bAnimated || aiGroupOf == None || aiGroupOf.Length != aiItemIDs.Length || aiGroupOf[i] < 0
			if n > 0 && afDelay > 0.0
				Utility.Wait(afDelay)
			endif
			DressIn(akActor, aiItemIDs[i])
			n += 1
		endif
		i += 1
	endwhile
	FourStim.HeelsChanged(aiActorID)  ; shoes may be back on (High Heels System)
EndFunction

; Equips aiItemID on akActor if they still have it and it isn't on.
Function DressIn(Actor akActor, int aiItemID) Global
	Form akItem = Game.GetForm(aiItemID)
	if akItem && akActor.GetItemCount(akItem) > 0 && !akActor.IsEquipped(akItem)
		akActor.EquipItem(akItem, false, true)
	endif
EndFunction

; Equip objects (docs\ACTORS.md): strap-ons, tongues and other items 4Stim
; puts on actors during scenes. Gives aiActorID each item they don't have and
; puts it on.
Function WearObject(int aiActorID, int[] aiItemIDs) Global
	Actor akActor = Game.GetForm(aiActorID) as Actor
	if akActor == None || aiItemIDs == None
		return
	endif
	int i = 0
	while i < aiItemIDs.Length
		Form akItem = Game.GetForm(aiItemIDs[i])
		if akItem
			if akActor.GetItemCount(akItem) == 0
				akActor.AddItem(akItem, 1, true)
			endif
			akActor.EquipItem(akItem, false, true)
		endif
		i += 1
	endwhile
EndFunction

; Takes the items off aiActorID (they keep them until the scene ends: an NPC
; would otherwise dress again).
Function TakeOffObjects(int aiActorID, int[] aiItemIDs) Global
	Actor akActor = Game.GetForm(aiActorID) as Actor
	if akActor == None || aiItemIDs == None
		return
	endif
	int i = 0
	while i < aiItemIDs.Length
		Form akItem = Game.GetForm(aiItemIDs[i])
		if akItem && akActor.IsEquipped(akItem)
			akActor.UnequipItem(akItem, false, true)
		endif
		i += 1
	endwhile
EndFunction

; The scene is over: the items come off and go away.
Function RemoveObjects(int aiActorID, int[] aiItemIDs) Global
	Actor akActor = Game.GetForm(aiActorID) as Actor
	if akActor == None || aiItemIDs == None
		return
	endif
	int i = 0
	while i < aiItemIDs.Length
		Form akItem = Game.GetForm(aiItemIDs[i])
		if akItem
			if akActor.IsEquipped(akItem)
				akActor.UnequipItem(akItem, false, true)
			endif
			if akActor.GetItemCount(akItem) > 0
				akActor.RemoveItem(akItem, 1, true) ; as OStim: the one it gave
			endif
		endif
		i += 1
	endwhile
EndFunction

; Jetpack abilities (4Stim.dll's TakeOffJetpacks): an ability spell giving
; an actor a jetpack (a script hands it out, as the Gutsy Thruster / Workshop
; Plus flight fix does) is taken away for the scene: the game fires a jetpack
; on the jump button whenever its actor is off the ground, which a scene
; actor always is.
Function TakeAbilities(int aiActorID, int[] aiSpellIDs) Global
	Actor akActor = Game.GetForm(aiActorID) as Actor
	int i = 0
	while akActor && i < aiSpellIDs.Length
		Spell s = Game.GetForm(aiSpellIDs[i]) as Spell
		if s
			akActor.RemoveSpell(s)
		endif
		i += 1
	endwhile
EndFunction

; Gives them back once everything the actor wore when they were taken is on
; again (redressing takes a while), waiting up to 20 seconds. If something
; stays off (bRedress off, the backpack left off), they stay away: the item's
; own script gives its ability back when it goes on again.
Function GiveAbilities(int aiActorID, int[] aiSpellIDs, int[] aiWornIDs) Global
	Actor akActor = Game.GetForm(aiActorID) as Actor
	if !akActor
		return
	endif
	float waited = 0.0
	bool dressed = false
	while !dressed && waited < 20.0
		dressed = true
		int w = 0
		while dressed && w < aiWornIDs.Length
			Form item = Game.GetForm(aiWornIDs[w])
			if item && !akActor.IsEquipped(item)
				dressed = false
			endif
			w += 1
		endwhile
		if !dressed
			Utility.Wait(1.0)
			waited += 1.0
		endif
	endwhile
	if !dressed
		Debug.Trace("[4Stim] " + akActor + ": not all back on after the scene, jetpack abilities not given back")
		return
	endif
	int i = 0
	while i < aiSpellIDs.Length
		Spell s = Game.GetForm(aiSpellIDs[i]) as Spell
		if s && !akActor.HasSpell(s)
			akActor.AddSpell(s, false)
		endif
		i += 1
	endwhile
EndFunction
