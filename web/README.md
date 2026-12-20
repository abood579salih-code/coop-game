# Browser co-op game (web/)

three.js (WebGPURenderer, falls back to WebGL2) + TypeScript + Vite. 1 to 4 players join by link.

- Play: https://abood579salih-code.github.io/shardborn/ (each link has a `?room=` code; share it to play together).
- Publishing: every merge that touches `web/` into the default branch rebuilds and publishes (`.github/workflows/web-deploy.yml`).
- Networking: `src/net.ts`, peer-to-peer WebRTC through Trystero (public Nostr relays for matchmaking, no game server). The oldest player in the room is the host.
- Updates: `version.json` is checked every minute; a banner asks players to refresh when a newer build is live or a friend is on another build (`src/version.ts`).
- Performance: F3 shows the overlay with Copy report / Download (`src/perf.ts`); the last 10 sessions are kept in localStorage `perfLog`. `?perf` opens it on load, `?webgl` forces WebGL2.
- Dev: `npm i`, `npm run dev`, `npm run check`.

## Credits

- Hero body and animations: [Universal Animation Library](https://quaternius.com/packs/universalanimationlibrary.html) by Quaternius, CC0 1.0 (`public/models/hero.glb`, license in `public/models/hero-LICENSE.txt`). Converted to a compact GLB with only the clips the game uses.
- Fonts: Barlow and Barlow Condensed by Jeremy Tribby, SIL Open Font License 1.1 (bundled from @fontsource).
- Smoke, dust and steam puff shapes: [Particle Pack](https://kenney.nl/assets/particle-pack) by Kenney (kenney.nl), CC0 1.0. Four smoke sprites (smoke_04, 07, 05, 08) packed into the channels of `public/fx/puffs.png`, license in `public/fx/puffs-LICENSE.txt`. Fetched from the CC0 mirror github.com/Calinou/kenney-particle-pack.
- Sound effects and music: made by the game itself in the browser (Web Audio synthesis, `src/audio/`), no third-party audio files, nothing to license.
