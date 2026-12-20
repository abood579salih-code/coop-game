# Opening Night · where the crew loses the thread

Paper review of Godot Level 1 at `2993d39`. The main pacing risk is a player completing a local action while three others still have the previous plan. Test what each player believes changed after a handoff.

## 1. Pacing graphs

Elapsed minutes from street control, with tension from 1 (breathing room) to 5 (immediate loss). These are proposed observation points for first runs without a capture. The experience flow supplies the early crew beats. Solo times are design hypotheses. I cannot tell from the docs how long players actually take or how stressed they feel.

| Four players | Beat · truck route | Tension |
|---|---|---|
| 0:00 | Street orientation and Doodle pickup | 1 |
| 1:00 | Choose and plant the truck | 2 |
| 2:15 | Suit boarding and role assignment | 3 |
| 2:45 | Dale and the turnstile | 4 |
| 3:35 | Lobby card handoff | 4 |
| 4:45 | Gallery distribution and regroup | 2 |
| 5:30 | Read the atrium patrol | 3 |
| 6:15 | Optional crown launch and recovery | 4 |
| 6:45 | Reassemble at the stair | 2 |
| 7:15 | Security screen and lookout | 3 |
| 8:10 | Laser crossing and code entry | 4 |
| 9:30 | Vault loadout and exit rehearsal | 2 |
| 10:15 | Lift, backtrack through security and descend to dock | 5 |
| 10:55 | Truck arrival if the listed 40 s holds | 1 |

| Solo | Beat · fire escape and terrace zip | Tension |
|---|---|---|
| 0:00 | Find the pen and learn the street | 1 |
| 1:35 | Choose zipline and locate the high rung | 2 |
| 3:10 | Use Doodle to reach the terrace and hook the line | 3 |
| 4:05 | Enter the roof hatch route, scout the mezzanine and mark the return door | 2 |
| 5:20 | Reach security via Laser Hall, watching the patrol | 4 |
| 7:25 | Read and retain the code alone | 3 |
| 8:35 | Return through the hall to the keypad | 4 |
| 10:30 | Vault, choose carry method and rehearse exit | 2 |
| 11:20 | Lift and retrace to the terrace | 5 |
| 11:55 | Zip arrival if the listed 35 s holds | 1 |

The solo trace takes the roof option from the fire escape after planting the zip. It assumes the roof hatch and reverse hall traversal are available on the first visit. Test those prerequisites before adopting it as guidance. If blocked, record the detour separately. The solo route skips the gallery reward loop, so timing it like a slower four-player trip would conceal a design difference.

**Clock correction.** `LEVEL_01_EXPERIENCE_FLOW.md` budgets 90 s and labels an 11:45 table as about 14 minutes. `level_01.gd` reads the 48 s difficulty override before the 90 s fallback. The authored 35/40/70 s routes leave +13/+8/−22 s. The difficulty note instead reports 37.5 s for the long way, leaving +10.5 s. Neither figure proves a solo carry. Time from lift to accepted extraction, including door actions and the final player, with the same loadout on each run.

## 2. Five most likely first-run stalls

1. **The wrong pickup becomes the plan.** A finder takes Doodle while somebody else commits to the high rung. Show the current holder beside the rung interaction and let a failed reach send that player a request.
2. **Half the party enters.** A successful turnstile crossing can look like a team-wide unlock. Show a local count of entrants until the last player passes or chooses another entrance. Give the outside player the next usable route.
3. **The optional crown becomes a compulsory puzzle.** A failed launch can consume the whole gallery cooldown. After one failed attempt show both outcomes, “Optional · Swap above” and “Continue · Security.” Preserve the setup for a retry.
4. **Two people solve different versions of the code task.** A reader may repeat a screen while the typist has moved on. Show the reader the number of accepted positions, without revealing any digits. Clear only on a confirmed reset.
5. **The first lift doubles as the first route briefing.** An unprepared hauler spends the margin deciding between stairs. At the prize, name the planted exit or fallback and the first two rooms. Remove the preview on lift.

## 3. Four-player participation by room

These are useful jobs a crew could divide, not claims that the game assigns roles. “Wait” means there is no fourth independent task I can substantiate. Branch rooms are alternatives.

| Room | Player 1 | Player 2 | Player 3 | Player 4 | Four distinct jobs? |
|---|---|---|---|---|---|
| Gala Street | Find pen | Plant exit | Scout van | Check alternate access | Yes, if split |
| Lobby | Draw attention | Take card | Watch patrol | Confirm regroup door | Yes, last two are soft roles |
| Hall of Borrowed Glory | Open case A | Open case B | Call Gary | Wait after pickup | No |
| Loading Dock | Check shutter | Scout vent | Watch gallery door | Wait | No |
| Atrium of Me | Launch | Ride | Track Shelly | Mark stair | Yes on the optional beat |
| Gift Shop | Find exit | Clear window | Wait | Wait | No, especially at the bottleneck |
| Holding Cells | Signal captive location | Free captive | Watch approach | Wait | No, conditional on capture |
| Security Office | Read | Distract Mo | Relay | Wait unless already at keypad | No when grouped |
| Laser Hall | Lead crossing | Call safe timing | Type | Wait for clearance | No, jobs occur in sequence |
| Mezzanine | Scout stair | Locate terrace | Watch patrol | Wait | No |
| The Vault | First carrier | Second carrier | Scout return | Confirm shortcut | Yes if two carry |
| Statue Terrace | Locate zip | Cover arrival | Wait | Wait | No |
| Roof | Check hatch | Plan descent | Wait | Wait | No |

Do not add four switches to every small room. Let a waiting player scout the next threshold and send a useful signal. Count seconds without a decision per player, excluding voluntary sightseeing. Prioritize the longest involuntary wait.

## 4. Stealth fairness

These are warning-loss hypotheses from the guard routes and connections. Whether a catch actually occurs before a readable warning, including the audio mix and sightline at player height, I cannot tell from the docs.

- **Street → lobby, g1 to g2.** Test the last suit passenger as the group separates. Does the new observer’s warning survive a change in controlled role? Keep the active threat direction visible through the transition.
- **Gallery → security stair, g3 and g6.** Approach from below while the upper patrol turns. Record the first frame of guard visibility, suspicion feedback and pursuit. A warning visible only above the landing is too late if alert already started below it.
- **Atrium void, g4 and g5.** A warning in the same horizontal direction can describe either floor. Test from the statue landing and beneath the mezzanine. Add an elevation mark only when the detecting guard is on another floor.
- **Security → Laser Hall, g6.** Repeat with one player reading and another entering digits. Verify the keypad does not cover the reader’s warning on that reader’s client. A teammate’s successful warning is not evidence the exposed player received one.

## 5. Ranked changes

References use the issue IDs in section (c) of `LEVEL_01_REVIEW.md`. S is local presentation, M crosses systems, L changes encounter rules.

| Rank | Call | Change and location | Why | Effort | Risk |
|---|---|---|---|---|---|
| 1 | AGREES P0-7 | Run a carry-by-route timing matrix before adjusting the collapse clock | Separates navigation loss from physically impossible travel | M | Expert test routes overstate beginner slack |
| 2 | NEW | Put the planted exit and first two turns beside the vault lift action | Protects the short decision window | S | A stale route can mislead after a shortcut opens |
| 3 | NEW | Show individual crossing state at the turnstile | The last passenger can recover without voice chat | M | Split crews can mistake a count for a required quorum |
| 4 | AGREES P1-6 | Mirror accepted keypad progress to the security reader | The reader knows when to stop repeating | M | Client prediction can report false acceptance |
| 5 | AGREES P1-4 | Test the stair from the lower player’s camera and expose an early directional warning if needed | Preserves a chance to retreat | M | Reveals patrols too far ahead |
| 6 | NEW | Route a high-rung help request to the Doodle holder | Gives a separated player a concrete job | S | Repeated requests become noise |
| 7 | NEW | Offer the security route after a failed crown launch | Keeps optional play from blocking the heist | S | Can discourage a second attempt |
| 8 | DISAGREES P0-1 | Make the street cue depend on party size and committed entry instead of always leading an unsuited player to the van | The solo rules exclude the two-person suit | M | A disconnect could redirect a crew mid-plan |

First playtest question, asked separately at the vault before anyone touches the prize — “Which exit did we set, and which door will you take first?” Record the answers before giving help.
