# Browser co-op game (web/)

three.js (WebGPURenderer, falls back to WebGL2) + TypeScript + Vite. 1 to 4 players join by link.

- Play: https://abood579salih-code.github.io/coop-game/ (each link has a `?room=` code; share it to play together).
- Publishing: every merge that touches `web/` into the default branch rebuilds and publishes (`.github/workflows/web-deploy.yml`).
- Networking: `src/net.ts`, peer-to-peer WebRTC through Trystero (public Nostr relays for matchmaking, no game server). The oldest player in the room is the host.
- Updates: `version.json` is checked every minute; a banner asks players to refresh when a newer build is live or a friend is on another build (`src/version.ts`).
- Performance: F3 shows the overlay with Copy report / Download (`src/perf.ts`); the last 10 sessions are kept in localStorage `perfLog`. `?perf` opens it on load, `?webgl` forces WebGL2.
- Dev: `npm i`, `npm run dev`, `npm run check`.
