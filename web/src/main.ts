import * as THREE from 'three/webgpu';
import { pass } from 'three/tsl';
import { bloom } from 'three/addons/tsl/display/BloomNode.js';
import { buildWorld } from './world';
import { LocalPlayer, makeAvatar, PLAYER_COLORS, smoothRemote } from './player';
import { describeMismatch, Net, roomFromUrl } from './net';
import { Perf, button, toast } from './perf';
import { BUILD, watchForUpdates } from './version';

const GAME_TITLE = 'Working Title';
const ui = document.getElementById('ui')!;
const canvas = document.getElementById('game') as HTMLCanvasElement;

async function main(): Promise<void> {
  const forceWebGL = new URL(location.href).searchParams.has('webgl'); // escape hatch for odd drivers
  const renderer = new THREE.WebGPURenderer({ canvas, antialias: false, powerPreference: 'high-performance', forceWebGL });
  await renderer.init();
  renderer.shadowMap.enabled = true;
  renderer.shadowMap.type = THREE.PCFShadowMap;
  renderer.toneMapping = THREE.ACESFilmicToneMapping;
  renderer.toneMappingExposure = 1.0;
  const backend = (renderer.backend as { isWebGPUBackend?: boolean }).isWebGPUBackend ? 'WebGPU' : 'WebGL2 (fallback)';

  // Resolution scale adapts to keep frame rate above 100.
  let renderScale = Math.min(devicePixelRatio, 1.5);
  const resize = () => {
    renderer.setPixelRatio(renderScale);
    renderer.setSize(innerWidth, innerHeight, false);
    camera.aspect = innerWidth / innerHeight;
    camera.updateProjectionMatrix();
  };

  const scene = new THREE.Scene();
  const camera = new THREE.PerspectiveCamera(62, innerWidth / innerHeight, 0.1, 400);
  resize();
  addEventListener('resize', resize);

  const world = buildWorld(scene);

  const pipeline = new THREE.RenderPipeline(renderer);
  const scenePass = pass(scene, camera);
  const sceneColor = scenePass.getTextureNode('output');
  pipeline.outputNode = sceneColor.add(bloom(sceneColor, 0.9, 0.5, 0.6));

  // Players
  const saved = JSON.parse(localStorage.getItem('player') ?? 'null') as { name: string; color: number } | null;
  const me = {
    v: BUILD,
    name: saved?.name ?? '',
    color: saved?.color ?? PLAYER_COLORS[Math.floor(Math.random() * PLAYER_COLORS.length)],
    joinedAt: Date.now() + Math.random(),
  };
  const myAvatar = makeAvatar(me.color);
  scene.add(myAvatar);
  const player = new LocalPlayer(myAvatar, camera, canvas);

  const net = new Net(roomFromUrl(), me);
  const remotes = new Map<string, { obj: THREE.Group; label: HTMLDivElement; color: number }>();

  // UI: lobby panel
  const lobby = document.createElement('div');
  lobby.className = 'lobby panel';
  ui.append(lobby);
  const renderLobby = () => {
    const rows = [`<li><span class="dot" style="background:#${me.color.toString(16).padStart(6, '0')}"></span>${esc(me.name || 'You')} <span class="muted">(you${net.isHost() ? ', host' : ''})</span></li>`];
    for (const p of net.peers.values()) {
      const c = p.hello?.color ?? 0x888888;
      rows.push(`<li><span class="dot" style="background:#${c.toString(16).padStart(6, '0')}"></span>${esc(p.hello?.name || 'Joining…')} <span class="muted">${p.pingMs == null ? '' : Math.round(p.pingMs) + ' ms'}</span></li>`);
    }
    lobby.innerHTML = `<h3>Room ${net.code}</h3><ul>${rows.join('')}</ul><div class="muted">${4 - 1 - net.peers.size > 0 ? 'Send the link to up to ' + (3 - net.peers.size) + ' friends' : 'Room is full'}</div>`;
    const copy = button('Copy invite link', async () => {
      try { await navigator.clipboard.writeText(location.href); toast('Invite link copied'); } catch { prompt('Copy this link:', location.href); }
    });
    copy.style.marginTop = '8px';
    lobby.append(copy);
  };
  net.onChange = renderLobby;
  renderLobby();

  // Version notices: a newer build published, or a friend on a different build.
  let banner: HTMLDivElement | null = null;
  const showBanner = (msg: string) => {
    if (!banner) {
      banner = document.createElement('div');
      banner.className = 'banner panel';
      ui.append(banner);
    }
    banner.replaceChildren(document.createTextNode(msg), button('Refresh', () => location.reload()));
  };
  watchForUpdates(() => showBanner('A new version is live. Refresh to update (friends need to refresh too).'));
  net.onVersionMismatch = (theirs, name) => showBanner(describeMismatch(theirs, name));

  // Start screen
  const start = document.createElement('div');
  start.className = 'start';
  start.innerHTML = `<div class="card panel"><h1>${GAME_TITLE}</h1><p class="muted">Co-op for 1 to 4 players · build ${BUILD}</p>
    <p><input id="name" maxlength="16" placeholder="Your name" /></p><p class="muted">WASD move · Shift sprint · Space jump · Mouse look · Esc release mouse · F3 performance</p>
    <p class="muted">Made by H1Bomba</p></div>`;
  const nameInput = start.querySelector('#name') as HTMLInputElement;
  nameInput.value = me.name;
  const play = button('Play', () => {
    me.name = nameInput.value.trim().slice(0, 16) || 'Player';
    localStorage.setItem('player', JSON.stringify({ name: me.name, color: me.color }));
    net.updateMe({ name: me.name });
    start.remove();
    canvas.requestPointerLock();
  });
  start.querySelector('.card')!.append(play);
  nameInput.addEventListener('keydown', (e) => { if (e.key === 'Enter') play.click(); });
  ui.append(start);
  canvas.addEventListener('click', () => { if (!start.isConnected) canvas.requestPointerLock(); });

  const help = document.createElement('div');
  help.className = 'help muted';
  help.textContent = 'F3: performance · Click to capture mouse';
  ui.append(help);

  // Performance log
  const perf = new Perf({
    backend,
    gpu: await gpuName(),
    peers: () => net.peers.size,
    pingMs: () => net.avgPing(),
    drawCalls: () => renderer.info.render.drawCalls,
    triangles: () => renderer.info.render.triangles,
    renderScale: () => renderScale,
  }, ui);
  if (new URL(location.href).searchParams.has('perf')) perf.toggle(true);

  // Main loop
  const timer = new THREE.Timer();
  let sendAcc = 0;
  let scaleCheck = 0;
  const v = new THREE.Vector3();
  renderer.setAnimationLoop((now: number) => {
    timer.update(now);
    const rawDt = timer.getDelta();
    perf.frame(rawDt * 1000, now);
    const dt = Math.min(rawDt, 1 / 20);

    player.update(dt);
    world.update(dt, player.pos);

    sendAcc += dt;
    if (sendAcc >= 1 / 20) { sendAcc = 0; net.broadcast(player.state()); }

    for (const [id, p] of net.peers) {
      let r = remotes.get(id);
      const c = p.hello?.color ?? 0x888888;
      if (!r || r.color !== c) {
        if (r) { scene.remove(r.obj); r.label.remove(); }
        const label = document.createElement('div');
        label.className = 'label';
        ui.append(label);
        r = { obj: makeAvatar(c), label, color: c };
        scene.add(r.obj);
        remotes.set(id, r);
      }
      if (p.state) smoothRemote(r.obj, p.state, dt);
      r.label.textContent = p.hello?.name ?? '';
      v.copy(r.obj.position).setY(r.obj.position.y + 2.1).project(camera);
      const vis = v.z < 1;
      r.label.style.display = vis ? 'block' : 'none';
      if (vis) r.label.style.left = `${(v.x * 0.5 + 0.5) * innerWidth}px`, r.label.style.top = `${(-v.y * 0.5 + 0.5) * innerHeight}px`;
    }
    for (const [id, r] of remotes) if (!net.peers.has(id)) { scene.remove(r.obj); r.label.remove(); remotes.delete(id); }

    // Every 3 s, nudge resolution to hold 100+ FPS (only when it clearly helps).
    scaleCheck += rawDt;
    if (scaleCheck > 3) {
      scaleCheck = 0;
      const target = Math.min(devicePixelRatio, 1.5);
      if (perf.fps < 100 && renderScale > 0.6) { renderScale = Math.max(0.6, renderScale - 0.1); resize(); }
      else if (perf.fps > 135 && renderScale < target) { renderScale = Math.min(target, renderScale + 0.1); resize(); }
    }

    pipeline.render();
  });

  (window as unknown as Record<string, unknown>).game = { renderer, scene, camera, net, perf, player };
}

async function gpuName(): Promise<string> {
  try {
    const gpu = (navigator as unknown as { gpu?: { requestAdapter: () => Promise<{ info?: Record<string, string> } | null> } }).gpu;
    const a = await gpu?.requestAdapter();
    if (a?.info) return [a.info.vendor, a.info.architecture, a.info.description].filter(Boolean).join(' ') || 'unknown';
  } catch { /* not available */ }
  return 'unknown';
}

function esc(s: string): string {
  return s.replace(/[&<>"']/g, (c) => `&#${c.charCodeAt(0)};`);
}

main().catch((err) => {
  console.error(err);
  ui.innerHTML = `<div class="start"><div class="card panel"><h1>Could not start</h1><p>${esc(String(err?.message ?? err))}</p><p class="muted">Use a recent Chrome or Edge. Build ${BUILD}</p></div></div>`;
});
