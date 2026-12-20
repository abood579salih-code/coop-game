# CAPERS · What a first-time pair needs to notice

Review of `ea45d4a`. Evidence comes from the supplied stills in `docs/screenshots/hud/` and `docs/screenshots/v3/`. They are examples of individual states. They cannot establish what appears together in the current build, how long it lasts or whether someone understood it. The design calls below extend review 020.

S means a local adjustment, M means coordinating multiple states, and L means changing encounter logic or authoring a new route. Rank 1 is the first change within each section.

## HUD style

1. **NEW · Reserve the caption area for speech. M.** In `pings.jpg`, a marker sits directly below the caption and its label almost reaches the bottom edge. Give the ping projector the actual caption rectangle from `game/ui/hud/caption_box.gd`, including the largest caption setting. Move an obstructed marker to the nearest free edge with a direction stem. A newcomer can follow a callout without missing dialogue. **Risk** — a displaced marker can imply the wrong floor. Preserve its elevation cue and distance.
2. **CONFIRMS §3.3 · Interrupt banter when the player goes down. S.** In `ko.jpg`, the welcome line shares the screen with KNOCKED OUT. Apply the plan’s priority rule across the KO screen and caption queue. Drop stale greetings and keep rescue instructions and accessible dialogue. The first question is who can help. **Risk** — losing a clue embedded in a joke. Tag required information before dropping lines.
3. **NEW · Separate alarm level from personal condition. M.** Both `alarm3.jpg` and `ko.jpg` use a red perimeter. Keep the edge treatment for personal danger. Pair the shared alarm counter in `alarm_meter.gd` with a distinct siren shape and a short stage name on escalation. A player can decide whether to seek cover or rescue a partner. **Risk** — extra text competes with the objective. Collapse the label after the announcement.
4. **NEW · Connect a fusion result to its source slots. S.** In `fusion.jpg` the gold result strip sits above two small badges. Repeat the two participating symbols at the start of the strip and retain the result name through the first use. A player can reconstruct the recipe without opening a menu. **Risk** — the strip can span too far in translation. Wrap the name separately.
5. **NEW · Test readability over two hostile backgrounds. S.** The alternating floor tiles in `gallery.jpg` and bright skylight in `atrium.jpg` make useful test scenes. Capture the same revive prompt seen in `hold.jpg` over each at 16:9 and 16:10. Add a local navy keyline only if the progress edge disappears. This protects the signal that tells a new player to keep holding. **Risk** — a heavy outline can make the progress gap look closed.

## Onboarding flow · first five minutes

1. **DISAGREES with §1.4 · Make the first objective match the first input. S.** In `level00_start.jpg` the objective asks for the staff door, the prompt asks for movement, and a gold arrow points left while an opening sits ahead. Instead of relying on spawn alignment alone, make the initial objective “Walk to the gold mark.” Reveal the door objective when the player reaches the turn. A first-timer gets one immediate destination. **Risk** — experienced players may run ahead. Resolve both conditions if they already reached the door.
2. **NEW · Give each partner an explicit role at the first joint action. M.** On the Level 00 fusion buzzer, show “You’re ready · waiting for [name]” to the first arrival and a single destination to the other player. Clear both messages on the same host acknowledgement. A learner knows whether to move or wait. **Risk** — stale names after disconnect. Recompute the missing role on roster changes.
3. **NEW · Teach a ping by giving it a consequence. M.** At the existing badge pickup, let the finder optionally mark it for their partner. Acknowledge the ping when the partner looks at the target. The cluster in `pings.jpg` is a reason to introduce only one marker here. This teaches silent coordination without another mandatory lesson. **Risk** — optional chatter distracts solo players. Skip the hint without a human partner.
4. **CONFIRMS §1.4 · Show which action changed the tracker. S.** In `tracker.jpg` two subgoals and a sprint reminder share the upper-left corner. Tick just the completed line and retire its input reminder before presenting the next verb. A novice can connect an action to the objective change. **Risk** — a delayed tick can feel like a lockout. Allow the next action immediately.
5. **NEW · Test one unaided transfer before the getaway. M.** At the final existing interaction, delay the contextual key reminder until the player hesitates, with immediate help available. Count first attempts completed without a reminder separately from assisted completions. This exposes memorized prompt following before the museum. **Risk** — hiding help can punish accessibility users. Respect always-on prompts.

## Movement feel

1. **NEW · Stabilize the first doorway crossing. M.** In `game/player/player_camera.gd`, test a diagonal backstep through the staff doorway while a teammate passes. Pull in immediately for solid geometry and delay the return until the clearance is stable. A new player should keep the exit in view during a correction. **Risk** — holding the close view can obscure the floor. Cap the delay and measure the recovery.
2. **CONFIRMS §4 · Verify reduced motion under combined events. S.** The camera code layers sprint FOV, bob, landing dip and shake. Test one sprint landing during an alarm with reduced motion enabled. Let the player keep footfall audio and the input acknowledgement when camera effects are suppressed. **Risk** — losing the sense of impact. Keep a short character-side compression cue.
3. **NEW · Preserve partner identity at arm’s length. M.** Test `game/player/camera_clip.gd` and the crew nameplates while two players trade places beside a pickup. Fade only the occluding body and retain a compact identifier above the interaction area. A beginner can tell whom they are reviving. **Risk** — a through-wall label could reveal unintended information. Respect existing visibility rules.
4. **NEW · Review direction changes from the player camera. S.** `sprint_pose.jpg` shows a lateral pose lineup. `player_view.jpg` shows a rear camera. Record a figure eight from the latter angle with each hero, including one abrupt stop at a pickup. Check whether facing and the intended interaction target agree before adding more animation. **Risk** — local footage can hide remote correction. Capture the partner’s view too.

## Top 5 to do first

1. Onboarding 1 — ask a new player to point to the first destination before moving.
2. HUD 1 — repeat the ping test at maximum caption size with no hidden marker labels.
3. Onboarding 2 — ask both players independently who still needs to act.
4. Movement 1 — repeat the doorway reversal without a second camera snap.
5. HUD 2 — trigger a knockout during a greeting and verify the rescue instruction survives.

I could not judge input latency, camera oscillation, animation blending, voice timing, network corrections or actual first-session completion rates from still images. The movement items are tests and proposed responses, not reproduced defects.
