class_name GuardBarks
extends RefCounted
## Bark ids and lines (Level 1 writing pass). Ids are the contract; audio/UI key off the id.
## LINES = generic barks any guard can say. PERSONAL = per-guard lines keyed by guard id, then bark id (plus &"idle").
## Use personal_line(guard_key, bark_id, i) first; it falls back to the generic line when a guard has none.

const LINES: Dictionary = {
	&"huh": ["Huh?", "Did that plant just move?", "Hello? Is this a bit?"],
	&"someone_there": ["Someone there?", "Who's there? I can hear you thinking.", "Hello? I'm coming over. Slowly. Professionally."],
	&"heard": ["I heard that. I think. I heard something-ish.", "Was that a footstep or my knee?", "Somebody there? Blink twice. Loudly."],
	&"heard_noise": ["That was a noise. I'm trained to notice noises.", "Museums are supposed to be quiet. That's the whole pitch.", "Exhibits don't clatter. I checked the manual."],
	&"spotted": ["HEY! Capes are not allowed in here!", "Intruder! On Opening Night! Rude!", "Stop! You're not on the guest list! I READ the list!"],
	&"spotted_shrunk": ["A tiny person! Somebody get a tiny net!", "Is that a bug? Bugs don't wear boots!", "Freeze, small fry! You're still trespassing, just less!"],
	&"spotted_grown": ["That is TOO MUCH person!", "Hey! You're over the height limit for this hallway!", "Big one! BIG ONE! Mind the chandelier!"],
	&"spotted_stretch": ["Your arm is in two rooms! Pick one!", "Hey, noodle! Arms inside the exhibit at all times!", "That's not a hose. Hoses don't wave."],
	&"spotted_phase": ["You came through the WALL? We have doors! Nice ones!", "Ghost! No, cape! No, both!", "Walls are just a suggestion to you people, huh?"],
	&"spotted_disguise": ["Wait. You're not me. I'M me!", "Nice uniform. Mine has a name tag, pal.", "Hold on. We don't have a Steve."],
	&"lost": ["Where'd they go? They were so... there.", "Come back! I had a whole speech!", "Lost 'em. Don't tell the boss. Or the plant."],
	&"lost_shrunk": ["It went under the bench. I am not a bench guy.", "Too small to chase. That's not in my contract.", "Lost the tiny one. Everybody check your shoes."],
	&"lost_phase": ["Right through the wall. Well, I'm not doing that.", "Gone through the plaster. Show-off.", "I tried following. The wall said no."],
	&"gave_up": ["Must have been rats.", "Probably the air conditioning. It has moods.", "Eh. If it's important, it'll happen again."],
	&"caught": ["Gotcha! Ooh, this is my first one!", "Got you! Hold still, I'm supposed to say a thing.", "To the cells! They're brand new. You'll be the first!"],
	&"swap": ["Wha? I was over THERE a second ago!", "Who moved me? I was mid-patrol!", "Okay, that's not where I parked myself."],
	&"lure": ["Ooh, what's that?", "That wasn't there before. I'd better stare at it.", "Somebody should look into that. I am somebody."],
	&"lure_snack": ["Is that a free snack? It's a free snack!", "Unattended treat. Finders keepers is a law, right?", "I shouldn't. I'm going to."],
	&"lure_door": ["Who left this open? Doors cost money!", "That door was closed. I closed it with my own elbow.", "Drafty. I'll just... go look."],
	&"sneeze": ["Ah... ah... CHOO! Sorry. New carpet.", "ACHOO! Excuse me, exhibits.", "Ah-CHOO! Ooh, that one had an echo."],
	&"back_to_work": ["Back to the route. Left foot, right foot.", "Nothing to see. Which is the job, really.", "Okay. Resuming looking important."],
}

## Guard keys match the Level 1 guards: dale=Doorman Dale, darlene=Desk Darlene, gary=Gary, shelly=Shelly, morris=Mezz Morris, mo=Monitor Mo.
const PERSONAL: Dictionary = {
	&"dale": {
		&"huh": ["Huh? Hold on, I feel one com... no. False alarm.", "Somebody knock? People usually knock. I love a knock."],
		&"spotted": ["HEY! Nobody gets in without a ticket or a ah... CHOO!", "You! I did not hold that door for you!"],
		&"lost": ["Lost 'em. My eyes were watering. It's the lilies.", "They got past the door. The ONE thing I guard."],
		&"gave_up": ["Probably just pollen. It's always pollen.", "Nobody there. Good. I need both hands for tissues."],
		&"caught": ["Gotcha! Don't worry, that's the clean hand.", "Caught you! Thirty years of doors finally pays off!"],
		&"back_to_work": ["Back to the door. It misses me.", "Door's still there. Good door."],
		&"idle": ["Velvet rope. Why is it always velvet? I'm allergic to velvet.", "A door is a wall that believes in people.", "Bless me. Nobody else is going to."],
	},
	&"darlene": {
		&"huh": ["Hello? Desk is open, hon. Desk is always open.", "Was that a visitor? I've got pamphlets!"],
		&"spotted": ["Hon! HON! You did not sign the visitor book!", "Security! And I was going to offer you a mint!"],
		&"lost": ["Gone. And right when I had a story going.", "Well, they left without a pamphlet. Their loss, hon."],
		&"gave_up": ["Nobody. I'll just tell the stapler about my weekend.", "Must be the vents. The vents never chat back."],
		&"caught": ["Got you, hon. Now, as I was saying about my sister...", "Caught! Sit tight, hon, I'll talk you through it."],
		&"back_to_work": ["Back to the desk. These pens won't straighten themselves.", "Okay, hon. I mean, okay, me."],
		&"idle": ["So I said to the boss, a guest book needs guests.", "Nine pens, all chained down. He trusts no one, hon.", "My sister says I talk too much. I told her for an hour."],
	},
	&"gary": {
		&"huh": ["Huh? Is this a guard thing? I'm new to guard things.", "Something moved. Is that my department?"],
		&"spotted": ["Hey! Stop! I think I'm supposed to say stop!", "Intruder! Oh no. That makes me the guard!"],
		&"lost": ["Lost them. In fairness, I interviewed for the cafe.", "They got away. A real guard would be upset."],
		&"gave_up": ["Nothing. Good. I don't know the next step anyway.", "I'll write it down as 'fine'."],
		&"caught": ["I caught one? I CAUGHT one! Who do I tell?", "Got you! Please don't ask me what happens now."],
		&"back_to_work": ["Back to patrolling. Which is walking, but worried.", "Resuming my post. I assume this is my post."],
		&"idle": ["The badge says Gary. So that part's right.", "I make a great scone. Nobody here has asked.", "The flashlight came with no instructions."],
	},
	&"shelly": {
		&"huh": ["Who's there? You're interrupting a moment with the statue.", "Was that you, sir? No. The statue never fidgets."],
		&"spotted": ["Intruder! Not in front of the statue!", "HEY! Those are his floors! He picked the marble!"],
		&"lost": ["Gone. I've failed him. And he's right there, watching.", "They slipped away. Don't look at me like that, sir."],
		&"gave_up": ["Nothing. The statue would have told me. In its way.", "All clear, sir. I mean, statue. I mean, sir."],
		&"caught": ["Caught you! He'll be so pleased. He won't say it, but still.", "Got one! Did you see that, sir? The statue saw."],
		&"back_to_work": ["Back to my post. Best view of the chin from here.", "Carry on, Shelly. He'd want you to carry on."],
		&"idle": ["They got the chin exactly right. Exactly.", "I polished the plaque twice. He deserves three.", "Some people see a statue. I see a mentor in bronze."],
	},
	&"morris": {
		&"huh": ["Huh? If that came from below, I'm not checking.", "Something moved. Please be on my level."],
		&"spotted": ["HEY! No running near the railing! Or at all!", "Intruder! Up here! Where it's HIGH!"],
		&"lost": ["They went over the railing. Brave. Foolish. Brave.", "Gone. I'd look down, but then I'd have looked down."],
		&"gave_up": ["Nothing up here. Down there is somebody else's problem.", "All clear. Eyes forward, Morris. Always forward."],
		&"caught": ["Got you! Now walk slowly and stay off the edge.", "Caught! Hold my arm. That's for me, not for you."],
		&"back_to_work": ["Back to the middle of the walkway. The safe part.", "Resume patrol. Hug the wall. Standard procedure."],
		&"idle": ["Half a floor up. Who needs half a floor?", "They said mezzanine. Nobody said balcony with ambition.", "Don't look down. Don't look down. Nice ceiling."],
	},
	&"mo": {
		&"huh": ["Huh? Camera four blinked. Or I did.", "Was that on a screen or in the room? I hate guessing."],
		&"spotted": ["Intruder on camera... wait, that's this room. HEY!", "Hey! You're not on any of my screens! You're HERE!"],
		&"lost": ["Lost them. I looked at the wrong screen. There are a lot.", "Gone. I'd chase, but the chair has no wheels."],
		&"gave_up": ["Nothing. Good. My soup is at the perfect temperature.", "Probably a smudge on the lens. Or my glasses. Or jam."],
		&"caught": ["Got you! One-handed! Didn't drop a crumb!", "Caught! Hold this sandwich. Do not eat it."],
		&"back_to_work": ["Back to the screens. And the pretzels. Mostly the pretzels.", "Sitting back down. Professionally."],
		&"idle": ["Nine screens and not one shows the vending machine.", "Crunchy snacks are a risk on a stakeout. I accept it.", "Camera two is my favorite. Good lighting, near the cafe."],
	},
}

static func count(bark_id: StringName) -> int:
	return (LINES[bark_id] as Array).size() if LINES.has(bark_id) else 0

static func line(bark_id: StringName, index: int) -> String:
	var n: int = count(bark_id)
	return "" if n == 0 else String((LINES[bark_id] as Array)[posmod(index, n)])

## Guard-specific line, falling back to the generic bark when this guard has none for the id.
static func personal_line(guard_key: StringName, bark_id: StringName, index: int) -> String:
	var mine: Dictionary = PERSONAL.get(guard_key, {})
	if mine.has(bark_id):
		var arr: Array = mine[bark_id]
		if not arr.is_empty():
			return String(arr[posmod(index, arr.size())])
	return line(bark_id, index)
