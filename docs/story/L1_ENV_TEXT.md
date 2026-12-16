# Level 1 environmental text (for the props thread to place)

Writer: story/dialogue thread. All lines are plain ASCII and under 90 characters. `\n` marks a line break. Items marked HINT quietly teach a trick; verify the mechanic before placing and cut the sign if the level differs. Existing plaques/signs stay in `game/levels/level_01/story/story_01.json`; these are additional.

## Room stamps (arrival title / subtitle)
Level 01 room display names are never shown on screen today; these are the stamps to show on first entry.
| Room id | Title | Subtitle |
|---|---|---|
| street | GALA STREET | Red carpet. Not for you. |
| gallery | HALL OF BORROWED GLORY | Borrowed. Indefinitely. |
| dock | LOADING DOCK | Deliveries in. Capes also in, apparently. |
| atrium | ATRIUM OF ME | You are here. So is he. Mostly he. |
| giftshop | GIFT SHOP | All exits lead here. He checked. |
| cells | HOLDING CELLS | For guests who touched things. |
| lobby | THE LOBBY | Please admire quietly. |
| security | SECURITY OFFICE | Nine screens. One chair. Many crumbs. |
| anteroom | LASER HALL | The red lines are not decorative. |
| mezzanine | THE MEZZANINE | Half a floor. Full view. |
| vault | THE VAULT | Where the good stuff sulks. |
| terrace | STATUE TERRACE | Twice life size. He insisted. |
| roof | THE ROOF | Nice night for a getaway. |

## Signs, posters, notes
1. street, banner over entrance: "GRAND OPENING TONIGHT\nEveryone is invited to watch from outside."
2. street, sandwich board: "Queue here to admire the building.\nQueue over there to admire it from the side."
3. lobby, sticky note on staff side of desk (HINT Darlene chats, stops watching): "Darlene: when you chat, you stop watching the gate.\nThis is the fourth note. - Mgmt"
4. lobby, notice by front door (HINT Dale sneezes every 30 s): "Dale's sneeze log: every 30 seconds, eyes shut each time.\nDale, please see a doctor."
5. gallery, wall sign: "DO NOT TOUCH. Do not point.\nPointing is touching with intent."
6. gallery, card under an empty hook: "Reserved for whatever it is you can do."
7. atrium, framed poster caption: "A portrait of me admiring a portrait of me.\nPlease admire both."
8. giftshop, shelf label: "Collector action figure. Do not remove from box.\nDo not even think loudly near the box."
9. giftshop, sign at the till: "All sales final.\nAll returns become exhibits."
10. dock, clipboard (HINT dock door stays open): "Tonight: 40 crates of glass cleaner.\nDock door stays propped until it is all in."
11. security, sticky note on a monitor (HINT Mo goes for snacks): "Mo: screens first, snacks second.\nNo."  (second line in different handwriting if possible)
12. anteroom, warning sign: "CAUTION: LASERS.\nThey do not hurt. They tattle."
13. mezzanine, railing notice (HINT Morris avoids the edge): "Morris does not look over the railing.\nPlease do not make him."
14. vault, memo by the door (HINT vent only fits a shrunk player): "The vent is far too small for a person.\nStop filing requests to widen it. - C"

## More exhibit plaques (in the Collector's voice)
1. SUPER SPEED. Taken from a woman who kept finishing my sentences. And my sandwich.
2. INVISIBILITY. Acquired, I am told. I have not actually seen it.
3. WEATHER CONTROL. Removed from a man who rained on exactly one parade. Mine.
4. SUPER HEARING. Its owner overheard me rehearsing my speech. He had notes.
5. TALKS TO PIGEONS. Seized because the pigeons were saying things about my hat.
6. THE FIRST STICKER. Not a power. Mother missed one. Do not breathe on it.

## Holding Cells graffiti and notes
1. Scratched on the wall: "Day 1. Touched a velvet rope. Worth it."
2. Tally marks, then: "Lost count. It has been an hour."
3. Note under the bunk: "He read me the whole audio guide. I confessed at track nine."

## Guard barks
Live in `game/ai/guard_barks.gd`: `LINES` (20 generic ids) and `PERSONAL` (dale, darlene, gary, shelly, morris, mo; ids huh, spotted, lost, gave_up, caught, back_to_work, idle). `guard_manager.gd` `_show_bark` already picks the personal line by the guard's last name word. `idle` lines are not wired yet: a guard patrol timer should call `GuardBarks.personal_line(key, &"idle", i)` every ~25 s with no other bark showing.
