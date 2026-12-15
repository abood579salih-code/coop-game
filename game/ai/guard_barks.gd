class_name GuardBarks
extends RefCounted
## Bark ids and placeholder lines. The writing pack (gpt-tasks/005) can replace LINES; ids are the contract.
## Audio/UI should key off the bark id; the text is for subtitles and the gray-box label.

const LINES: Dictionary = {
	&"huh": ["Huh?", "Did that plant just move?", "Hello? Is this a bit?"],
	&"heard": ["Who's stomping?", "Was that a sneaker squeak?", "I heard that. I think. Did I?"],
	&"heard_noise": ["What was THAT?", "That sounded expensive."],
	&"spotted": ["HEY! Capes are not allowed in here!", "You there! With the spandex!", "Intruder! An actual one!"],
	&"spotted_shrunk": ["Is that... a very small burglar?", "Somebody call pest control! And the police!"],
	&"spotted_grown": ["How did I NOT see you?!", "Sir. SIR. You are too large for this exhibit."],
	&"spotted_stretch": ["Whose arm is that? WHOSE ARM IS THAT?", "Noodle person! We have a noodle person!"],
	&"spotted_phase": ["A ghost! A ghost with a backpack!", "You're see-through! That's cheating!"],
	&"spotted_disguise": ["Wait a minute... you have six legs.", "New guy, why is your stomach whispering?"],
	&"lost": ["Where'd they go?", "I blinked. I shouldn't have blinked."],
	&"lost_shrunk": ["They were RIGHT here. Tiny, but here.", "Checking under the bench... nope."],
	&"lost_phase": ["They walked through the wall. I'm not writing that in the report.", "Walls are supposed to WORK."],
	&"gave_up": ["Must have been rats.", "Probably the wind. Indoors.", "I am not paid enough to look harder."],
	&"caught": ["Gotcha! Wow, I actually got one!", "And THAT is employee of the month."],
	&"swap": ["Wait, you were over THERE.", "Did you two just... no. No no no."],
	&"lure": ["Ooh, what's that?", "That wasn't here before."],
	&"lure_snack": ["Is that a DONUT?", "Free snack. Finally, a perk."],
	&"lure_door": ["Was that door always there?", "I don't remember a door. I'd remember a door."],
	&"sneeze": ["Ah... ah... ACHOO!", "Stupid lilies. ACHOO!"],
	&"back_to_work": ["Back to walking in a rectangle.", "Nothing to see. Story of my shift."],
}

static func count(bark_id: StringName) -> int:
	return (LINES[bark_id] as Array).size() if LINES.has(bark_id) else 0

static func line(bark_id: StringName, index: int) -> String:
	var n: int = count(bark_id)
	return "" if n == 0 else String((LINES[bark_id] as Array)[posmod(index, n)])
