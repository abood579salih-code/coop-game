# CAPERS: networking QA (online co-op under real conditions)

Date: 2026-12-15. Godot 4.8, ENet listen server, 4 players max, friends join by IP or Tailscale.
Everything here was tested in the cloud container with real separate game processes talking over UDP,
with a bad-network simulator in the middle. Nothing was tested across the real internet yet: see "What to try with friends".

## TL;DR

- The game stays playable at 200-280 ms round trip with 2% packet loss. Movement, powers, guards and the heist loop all
  replicate. The scripted test bots start to miss at that latency, but they fail on timing, not because the netcode breaks.
- New in `game/net_extra/`: a lag/loss simulator, a join handshake (version check, lobby full, level sync), friendly
  error messages, a clean "host ended the game", and automatic rejoin that gives a dropped player back their colour,
  position and powers.
- Bandwidth is small: the host uploads at most about 370 kbps with 4 players, about 120 kbps per client.
  Any home connection copes.
- Host migration is not built, on purpose. If the host quits, everyone gets a clear message. See "Host leaving".

## How to test bad networks yourself

The lag simulator is a small UDP relay. It works on Windows and needs no admin rights.

```
# 1. host normally on 7777
godot --path game -- --host --port=7777
# 2. start the simulator: listens on 7778, forwards to the host, 100 ms each way, up to 40 ms jitter, 2% loss
godot --headless --path game -s res://net_extra/lag_proxy.gd -- --listen=7778 --target=127.0.0.1:7777 --delay=100 --jitter=40 --loss=2
# 3. clients join port 7778 instead of 7777
godot --path game -- --join=127.0.0.1 --port=7778
```

Options: `--delay=ms` is one-way, so 100 gives about 200 ms ping. `--jitter=ms` adds a random extra delay per
packet, so packets can arrive out of order. `--loss=pct` drops packets at random. `--cut=N:start:secs` makes client N
drop out completely (a Wi-Fi dropout). `--stats=file.json` writes the packet and byte counts.

Press **F3** in game for the connection readout: ping, packet loss and peer count, coloured green, yellow or red.

The whole automated suite can run behind the simulator:
`LAG="delay=100 jitter=40 loss=2" tools/run_tests.sh`. The test runner ignores two harmless engine warnings that only
appear under lag; they are explained under "Engine noise".

## What was tested and the results

### New automated network tests (all pass, in `tools/run_tests.sh`, checker `game/tests/check_nq_logs.gd`)

| Test | What happens | Result |
|---|---|---|
| `nq_version` | A client with an older network version joins | Told "Version mismatch... download the latest ZIP again", back to menu, host unaffected |
| `nq_full` | 5 players try to join a 4-player game | The 5th is told "The heist is full (4/4)"; the 4 others keep playing |
| `nq_level` | Client picked another level in the menu | Client switches to the host's level before anything spawns, and joins normally |
| `nq_host_quit` | Host quits while a client plays | Client sees "The host ended the game" immediately, with no 8 s wait and no rejoin attempts |
| `nq_bad_ip` | Client joins an address where nobody hosts | After 8 s: "No answer from IP:port. Check the IP and port, that the host pressed Host, and Tailscale/firewall" |
| `nq_rejoin` | Client's connection dies for 10 s mid-heist | Drop noticed in about 5-6 s. The client rejoins by itself and gets the same colour, position and Shrink power back |
| `nq_rejoin_stale` | Same, but the client comes back before the host has noticed the drop | The host swaps out the dead connection at once, so there is no ghost player |
| `nq_lag_four` | 4 players at 60 ms ± 30 ms with 1% loss | Everyone sees everyone; clients measure about 170 ms ping; host upload peak 155 kbps |

Without lag the whole suite passes: 258 checks including the new network tests, on the latest main branch.

### The existing test suite behind the simulator

There are 18 gameplay scenarios: four players, interact, revive, powers and fusions, Big Guy, slice heist, Level 01
and movement.

| Profile (one-way) | Round trip measured | Scenarios failing | Why |
|---|---|---|---|
| 25 ms ± 10, 0% loss (good Wi-Fi, same city) | ~60 ms | 1 (mv_mantle, 0.54 m vs 0.5 m limit) | Measurement: the check assumes zero latency (see below) |
| 50 ms ± 20, 1% loss (typical friends over Tailscale) | ~120 ms | 3 (revive, mv_mantle, one engine warning) | Bot timing |
| 100 ms ± 40, 2% loss (cross-country / bad Wi-Fi) | ~260 ms | 5 (revive, pl_body, bg_bust, sl_guard, mv_mantle) | Bot timing |
| 100 ms ± 100, 5% loss (awful) | ~300 ms | 7 (+ bg_four, pl_fusion_b, l1_full) | Bot timing, and out-of-order joins |

**Every failure was traced to the scripted bots, not the netcode.** The bots press keys on a fixed clock that starts
when they spawn. They do not look at the game. At 200+ ms:

- **pl_body**: the bot pressed Shrink 0.5 s after spawning, before the test power had arrived (0.75 s at that ping).
  Also, jitter swapped two clients' join order, so the Doodle and Grow bots stood in each other's spawn spots.
  A human only presses a power they can see in their slot.
- **revive**: the host bot turns toward where the downed client *was* 130 ms ago, walks a fixed 0.8 s, and ends 3.1 m
  away. Its interact then hits the nearby lever instead. A human walks up to the body.
- **bg_bust / bg_four**: the clients quit 0.3 s before the scripted "get up" check (too small a margin once boarding
  is 0.13 s later). At 5% loss the boarding order, and so the Legs/Hat/Arms/Head roles, came out in a different order
  than the script expects.
- **sl_guard**: joining took about 1 s longer, so when the bot warped in front of the guard, the guard had already
  patrolled past and was facing away.
- **mv_mantle** (remote player smoothness): the check compares what a client sees against the truth exactly 100 ms
  earlier. With lag the picture is naturally 100 ms *plus* the network delay behind. Measured against the best-fitting
  delay, the remote player is smooth: 95% of samples are within 0.12-0.17 m of the true path at every profile, and
  0.32 m at worst. Interpolation works; only the test's assumption is wrong.

Suggested test fixes, none of them game changes: bots that wait for a condition, for example "my power slot is
filled", instead of a fixed time. Spawn spots by client name, not by join order. Bigger quit-after margins in the
`bg_*` scenarios. A latency-aware `mv_mantle` check.

### Bandwidth (host side, measured by ENet, 100 ms profile)

| Scenario | Players | Host upload peak | Host download peak |
|---|---|---|---|
| Big Guy, 4 in the suit (`bg_four`) | 4 | 368 kbps | 151 kbps |
| Powers lab, 4 players (`pl_*`) | 4 | 329 kbps | 154 kbps |
| Four players walking | 4 | 153 kbps | 152 kbps |
| Slice heist with guards | 2 | 77 kbps | 17 kbps |
| Level 01 | 2 | 20 kbps | 16 kbps |

So each client downloads about 120 kbps and uploads about 50 kbps. The host needs well under 1 Mbps upload.
The sync rate is 30 Hz (`replication_interval = 0.033` on the player).

## How the robustness features work (game/net_extra/)

- `net_guard.gd` (autoload `NetGuard`) does all of the below. It uses Godot's built-in multiplayer authentication:
  until both sides finish the handshake, the new player gets no game packets at all.
  - **Handshake**: the client sends its network version, level, name and a random per-launch token. The host answers
    "welcome, we're playing level X" or a reason for refusing. `NetGuard.PROTOCOL` must be bumped whenever RPCs,
    synced properties or replicated scenes change.
  - **Timeouts**: a dead connection is noticed in 3-8 s. ENet's default is up to 30 s. Connecting gives up after 8 s
    with advice.
  - **Messages**: every way a game can end puts a sentence on the menu, in orange above the Name field: rejected,
    host ended it, lost connection, couldn't reach, port busy.
  - **Rejoin**: if a client loses the connection mid-heist, it re-enters the level and joins again by itself, up to 3
    tries. The host remembers each leaver by token, or by name after a full restart of the game, and restores their
    colour, position and powers.
  - **Host leaving**: when the host quits (menu, `--quit-after`, or the window's X), it sends "host ended the game" and
    waits 150 ms so the message arrives before the disconnect.
  - **Stats**: `NetGuard.stats()` gives ping, loss and kbps. It is logged as `net_stats` every 5 s in test runs and
    shown by the F3 overlay (`net_overlay.gd`).
- `lag_proxy.gd`: the bad-network simulator above.

### Hooks in core files (small, listed for the main thread)

- `autoload/Net.gd`: calls into NetGuard in `host`, `join`, `shutdown`, `_add_player` (keep colour on rejoin) and
  `_register` (only handshaken peers). It allows 5 ENet connections instead of 3, so a 5th player gets the "full"
  message instead of silence. `Log.event` in `_on_server_disconnected` now runs after `shutdown()`. This fixes an
  existing "multiplayer instance isn't currently active" error every time the host dropped.
- `main.gd`: two signal hooks (`level_required`, `rejoin_requested`). `_clear()` now removes old nodes from the tree
  before freeing them, so a newly loaded level keeps its exact node path (`/root/Main/World`) even within the same frame.
- `ui/menu.gd`: shows `NetGuard.last_message` and pre-fills the last IP used.
- `project.godot`: the `NetGuard` autoload.
- `tools/run_tests.sh`: opt-in `LAG=...`, plus the `nq_*` scenarios.

## Host leaving: why no host migration

The host runs everything that matters: guards, alarms, doors, the collapse timer, power pickups and fusions.
Migrating means another player's machine takes all of that over mid-heist, and with direct IP or Tailscale the other
players may not even be able to reach each other. That is a lot of fragile code for a game played by 4 friends who are
usually on voice together. Instead, the host leaving ends the heist cleanly with a clear message, and a dropped *client*
rejoins by itself. If friends find they really miss it, the cheaper next step is "host can save mid-heist and re-host",
not live migration.

## Known gaps (worth a fix by the main thread)

1. **Late joiners and rejoiners don't see doors that are already open** (doodled openings, Big Door, keycard doors,
   Level 01 gates are partly covered by `_sync_gates`). This is already noted in ARCHITECTURE.md. It matters more now
   that rejoin exists. Fix: each opener sends its current state in a host `player_joined` handler, as `Game._apply_all`
   does.
2. **Interaction priority**: when a downed teammate and a lever are both in range, interact picks the lever (seen in
   the revive test). Prefer revive targets.
3. **What the host sees of a client is about one network delay old** (owner-authoritative movement). Guards on the
   host judge a client by where it was 50-130 ms ago. That is fine for co-op. Just don't tune guard cones to the
   centimetre.
4. **Two players with the same name**: after a full game restart, the name match could hand one player the other's
   saved state. Only within the same session, and only colour, position and powers. Low risk; tell friends to use
   different names.
5. Rejoin restores position, powers and colour, but not carried objects, knocked-out state or Big Guy seat.

## Engine noise under lag (harmless)

Two Godot engine messages show up only with jitter or loss. Both mean "a packet arrived a moment before Godot knew who
sent it, so it was dropped", which is harmless:

- `Parameter "pinfo" is null`: a relayed packet from another client arrived before the host's "peer connected" notice.
- `... SYS_COMMAND_AUTH`: a game packet overtook the last handshake packet.

`tools/run_tests.sh` ignores exactly these two only when `LAG` is set.

## What to try with friends (real internet, not done yet)

1. Host on the laptop, friends join over Tailscale. Everyone presses F3 and notes the ping.
2. One friend turns Wi-Fi off for 5 s mid-heist: they should see "Connection lost. Rejoining (1/3)..." and pop back in
   with their power.
3. Host quits: everyone should see "The host ended the game."
4. Someone with an old ZIP joins: they should get the version message.
