import { joinRoom, type Room } from 'trystero';
import { BUILD, isNewer } from './version';

/**
 * Peer-to-peer networking: players find each other through public relays using the
 * room code in the link, then talk directly over WebRTC. No game server to run.
 * Each player owns their own avatar; the "host" (oldest player in the room) will own
 * shared things like enemies once a game is built on top.
 */
export interface Hello { v: string; name: string; color: number; el: number; joinedAt: number }
/**
 * anim: 0 ground, 1 air, 2 down, 3 riding, 4 pulling up onto a ledge. Optional (third-person animation): pi = look pitch,
 * m = movement bits (1 sliding, 2 gliding, 4 slamming, 8 holding an ability), c = [cast counter, kind, charged].
 */
export interface AvatarState { p: [number, number, number]; yaw: number; anim: number; t: number; hp: number; pi?: number; m?: number; c?: [number, number, number] }

export interface RemotePeer {
  id: string;
  hello: Hello | null;
  state: AvatarState | null;
  prev: AvatarState | null;
  receivedAt: number;
  pingMs: number | null;
}

const APP_ID = 'h1bomba-coop-web-v1';
const ROOM_CHARS = 'abcdefghjkmnpqrstuvwxyz23456789';

export function roomFromUrl(): string {
  const url = new URL(location.href);
  let room = url.searchParams.get('room')?.toLowerCase() ?? null;
  if (!room || !/^[a-z0-9]{4,16}$/.test(room)) {
    room = Array.from({ length: 6 }, () => ROOM_CHARS[Math.floor(Math.random() * ROOM_CHARS.length)]).join('');
    url.searchParams.set('room', room);
    history.replaceState(null, '', url);
  }
  return room;
}

export class Net {
  readonly peers = new Map<string, RemotePeer>();
  readonly room: Room;
  private sendHello: (d: Hello, o?: { target?: string }) => Promise<void>;
  private sendState: (d: AvatarState) => Promise<void>;
  onChange: () => void = () => {};
  onVersionMismatch: (theirs: string, name: string) => void = () => {};

  constructor(public readonly code: string, public me: Hello) {
    // ?relay=ws://... points matchmaking at a private test relay (used for automated co-op tests).
    const relay = new URLSearchParams(location.search).get('relay');
    this.room = joinRoom(relay ? { appId: APP_ID, relayConfig: { urls: [relay] }, rtcConfig: { iceServers: [] } } : { appId: APP_ID }, code);
    this.countTraffic();
    const hello = this.room.makeAction<Hello>('hello');
    const state = this.room.makeAction<AvatarState>('st');
    this.sendHello = (d, o) => hello.send(d, o);
    this.sendState = (d) => state.send(d);

    this.room.onPeerJoin(({ peerId }) => {
      this.peer(peerId);
      void this.sendHello(this.me, { target: peerId });
      this.onChange();
    });
    this.room.onPeerLeave(({ peerId }) => {
      this.peers.delete(peerId);
      this.onChange();
    });
    hello.onMessage((d, { peerId }) => {
      const p = this.peer(peerId);
      p.hello = d;
      if (d.v !== BUILD) this.onVersionMismatch(d.v, d.name);
      this.onChange();
    });
    state.onMessage((d, { peerId }) => {
      const p = this.peer(peerId);
      if (p.state && d.t <= p.state.t) return; // late packet
      p.prev = p.state;
      p.state = d;
      p.receivedAt = performance.now();
    });
    setInterval(() => this.measurePings(), 3000);
  }

  private peer(id: string): RemotePeer {
    let p = this.peers.get(id);
    if (!p) {
      p = { id, hello: null, state: null, prev: null, receivedAt: 0, pingMs: null };
      this.peers.set(id, p);
    }
    return p;
  }

  private async measurePings(): Promise<void> {
    let changed = false;
    for (const p of this.peers.values()) {
      const before = p.pingMs == null ? -1 : Math.round(p.pingMs);
      try { p.pingMs = await this.room.ping(p.id); } catch { /* peer leaving */ }
      if ((p.pingMs == null ? -1 : Math.round(p.pingMs)) !== before) changed = true;
    }
    if (changed) this.onChange(); // the party lists show pings: redraw only when one changed
  }

  updateMe(me: Partial<Hello>): void {
    Object.assign(this.me, me);
    void this.sendHello(this.me);
    this.onChange();
  }

  broadcast(s: AvatarState): void {
    if (this.peers.size) void this.sendState(s);
  }

  /** The player who joined first is the host. Everyone agrees on this without talking. */
  isHost(): boolean {
    for (const p of this.peers.values()) {
      if (p.hello && p.hello.joinedAt < this.me.joinedAt) return false; // joinedAt carries a random fraction, so ties don't happen
    }
    return true;
  }

  /** Messages sent / received per action since the start (the F3 report shows rates; floods show up here). */
  readonly traffic: Record<string, { out: number; in: number; bytesOut: number; bytesIn: number }> = {};
  private trafficStart = performance.now();

  /** Wraps every action's send and onMessage to count messages (and bytes of binary ones). */
  private countTraffic(): void {
    type Act = { send: (d: unknown, o?: unknown) => Promise<void>; onMessage: (fn: (d: unknown, m: unknown) => void) => unknown };
    const room = this.room as unknown as { makeAction: (name: string) => Act };
    const make = room.makeAction.bind(room);
    const size = (d: unknown) => d instanceof ArrayBuffer ? d.byteLength : ArrayBuffer.isView(d) ? d.byteLength : 0;
    try {
      room.makeAction = (name: string) => {
        const a = make(name);
        const t = (this.traffic[name] ??= { out: 0, in: 0, bytesOut: 0, bytesIn: 0 });
        try {
          const send = a.send.bind(a), on = a.onMessage.bind(a);
          a.send = (d, o) => { t.out++; t.bytesOut += size(d); return send(d, o); };
          a.onMessage = (fn) => on((d, m) => { t.in++; t.bytesIn += size(d); fn(d, m); });
        } catch { /* read-only action object: not counted */ }
        return a;
      };
    } catch { /* not counted */ }
  }

  /** Per-action message rates since joining, e.g. "snap out 20/s in 0/s 9 KB/s". */
  trafficSummary(): Record<string, string> {
    const sec = Math.max(1, (performance.now() - this.trafficStart) / 1000);
    const out: Record<string, string> = {};
    for (const [k, t] of Object.entries(this.traffic)) {
      if (!t.out && !t.in) continue;
      const kb = (t.bytesOut + t.bytesIn) / 1024 / sec;
      out[k] = `out ${(t.out / sec).toFixed(1)}/s in ${(t.in / sec).toFixed(1)}/s${kb > 0.05 ? ` ${kb.toFixed(1)} KB/s` : ''}`;
    }
    return out;
  }

  avgPing(): number | null {
    const v = [...this.peers.values()].map((p) => p.pingMs).filter((x): x is number => x != null);
    return v.length ? v.reduce((a, b) => a + b, 0) / v.length : null;
  }
}

export function describeMismatch(theirs: string, name: string): string {
  return isNewer(theirs, BUILD)
    ? `${name || 'A friend'} has a newer version. Refresh the page to update.`
    : `${name || 'A friend'} is on an older version. Ask them to refresh their page.`;
}
