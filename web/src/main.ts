import * as THREE from 'three/webgpu';
import { pass, renderOutput } from 'three/tsl';
import { bloom } from 'three/addons/tsl/display/BloomNode.js';
import { fxaa } from 'three/addons/tsl/display/FXAANode.js';
import { grade } from './env/grade';
import { buildWorld } from './world';
import { Game } from './game/game';
import { preloadHeroes } from './game/heroes';
import { El, ELEMENTS, INFO } from './game/elements';
import { describeMismatch, Net, roomFromUrl } from './net';
import { Perf, button, toast } from './perf';
import { BUILD, watchForUpdates } from './version';
import { onSettings, settings, settingsPanel } from './settings';

const GAME_TITLE = 'SHARDBORN';
const ui = document.getElementById('ui')!;
const canvas = document.getElementById('game') as HTMLCanvasElement;

async function main(): Promise<void> {
  const testMode = new URL(location.href).searchParams.has('test'); // automated screenshots: act as if the mouse is captured
  const forceWebGL = new URL(location.href).searchParams.has('webgl'); // escape hatch for odd drivers
  const renderer = new THREE.WebGPURenderer({ canvas, antialias: false, powerPreference: 'high-performance', forceWebGL });
  await renderer.init();
  renderer.shadowMap.enabled = true;
  renderer.shadowMap.type = THREE.PCFShadowMap;
  renderer.toneMapping = THREE.ACESFilmicToneMapping;
  renderer.toneMappingExposure = 1.0;
  const backend = (renderer.backend as { isWebGPUBackend?: boolean }).isWebGPUBackend ? 'WebGPU' : 'WebGL2 (fallback)';

  // Resolution scale adapts to keep frame rate above 100.
  const targetScale = () => settings.quality === 'low' ? 0.75 : Math.min(devicePixelRatio, 1.5);
  let renderScale = targetScale();
  const resize = () => {
    renderer.setPixelRatio(renderScale);
    renderer.setSize(innerWidth, innerHeight, false);
    camera.aspect = innerWidth / innerHeight;
    camera.updateProjectionMatrix();
  };

  const scene = new THREE.Scene();
  const camera = new THREE.PerspectiveCamera(62, innerWidth / innerHeight, 0.1, 1500);
  resize();
  addEventListener('resize', resize);

  const world = buildWorld(scene);
  preloadHeroes();

  // Post: bloom on HDR, a light painterly grade (saturation lift, warm highlights / cool shadows,
  // soft vignette), then tone mapping and FXAA on the final image.
  const pipeline = new THREE.RenderPipeline(renderer);
  pipeline.outputColorTransform = false;
  const scenePass = pass(scene, camera);
  const sceneColor = scenePass.getTextureNode('output');
  const withBloom = sceneColor.add(bloom(sceneColor, 0.42, 0.5, 1.05));
  const finish = (c: Parameters<typeof grade>[0]) => fxaa(renderOutput(grade(c)) as unknown as Parameters<typeof fxaa>[0]);
  const outBloom = finish(withBloom), outPlain = finish(sceneColor);
  let bloomOn: boolean | null = null;
  onSettings(() => {
    if (bloomOn !== settings.bloom) { bloomOn = settings.bloom; pipeline.outputNode = bloomOn ? outBloom : outPlain; pipeline.needsUpdate = true; }
    scene.traverse((o) => { if ((o as THREE.DirectionalLight).isDirectionalLight && !o.userData.noShadow) o.castShadow = settings.shadows; });
    const t = targetScale(); if (settings.quality !== 'auto' && renderScale !== t) { renderScale = t; resize(); }
  });

  // Players
  const saved = JSON.parse(localStorage.getItem('player') ?? 'null') as { name: string; el: number } | null;
  const me = {
    v: BUILD,
    name: saved?.name ?? '',
    el: saved?.el ?? El.Fire,
    color: INFO[(saved?.el ?? El.Fire) as El].color,
    joinedAt: Date.now() + Math.random(),
  };
  const net = new Net(roomFromUrl(), me);
  let game: Game | null = null;

  // UI: lobby panel
  const lobby = document.createElement('div');
  lobby.className = 'lobby panel';
  ui.append(lobby);
  const renderLobby = () => {
    const dot = (el: number) => `<span class="dot" style="background:#${INFO[el as El].color.toString(16).padStart(6, '0')}"></span>`;
    const rows = [`<li>${dot(me.el)}${esc(me.name || 'You')} <span class="muted">(you${net.isHost() ? ', host' : ''})</span></li>`];
    for (const p of net.peers.values()) {
      rows.push(`<li>${dot(p.hello?.el ?? 0)}${esc(p.hello?.name || 'Joining…')} <span class="muted">${p.pingMs == null ? '' : Math.round(p.pingMs) + ' ms'}</span></li>`);
    }
    lobby.innerHTML = `<h3>Room ${net.code}</h3><ul>${rows.join('')}</ul><div class="muted">${net.peers.size < 3 ? 'Send the link to up to ' + (3 - net.peers.size) + ' friends' : 'Room is full'}</div>`;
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

  // Start screen: name and element.
  const start = document.createElement('div');
  start.className = 'start';
  start.innerHTML = `<div class="card panel"><h1>${GAME_TITLE}</h1><p class="muted">Co-op for 1 to 4 players &middot; build ${BUILD}</p>
    <p><input id="name" maxlength="16" placeholder="Your name" /></p>
    <div class="elements"></div>
    <p class="muted">WASD move &middot; Space jump / double jump (Air: hold to glide) &middot; Shift element move (rocket, geyser, pillar, blink, gust) &middot; C slide, or slam from the air &middot; Left click attack (Earth: hold to charge) &middot; Right click technique &middot; Q ultimate &middot; E revive &middot; V third / first person &middot; F3 performance</p>
    <p class="muted">Made by H1Bomba &middot; hero animations: Universal Animation Library by Quaternius (CC0)</p></div>`;
  const nameInput = start.querySelector('#name') as HTMLInputElement;
  nameInput.value = me.name;
  const elBox = start.querySelector('.elements') as HTMLDivElement;
  const drawElements = () => {
    elBox.innerHTML = '';
    for (const el of ELEMENTS) {
      const i = INFO[el];
      const b = document.createElement('button');
      b.className = 'element' + (me.el === el ? ' on' : '');
      b.style.setProperty('--c', '#' + i.color.toString(16).padStart(6, '0'));
      b.innerHTML = `<strong>${i.name}</strong><span>${i.blurb}</span><small>${i.tech.name} &middot; ${i.ult.name}</small>`;
      b.addEventListener('click', () => { me.el = el; me.color = i.color; drawElements(); });
      elBox.append(b);
    }
  };
  drawElements();
  /**
   * Build every effect's GPU pipeline before the first fight. WebGPU builds a pipeline the first time an
   * object is drawn, and on Windows (D3D12) each one can stall a frame for 50-300 ms: without this, the first
   * Cutter, first hit, first dust puff... each froze the game. Pooled effects are hidden until used, so on the
   * first game frame (and again a second later, for things created lazily) they are all shown, shrunk to nothing,
   * and that frame renders through the real pipeline: same passes, shadow map and post, so it builds exactly the
   * pipelines the game asks for later. (Not compileAsync: it keys pipelines to the canvas, not the scene pass.)
   */
  let warmFrames: number[] = [];
  const prewarmRender = () => {
    const shown: { o: THREE.Object3D; s: THREE.Vector3 }[] = [];
    const culled: THREE.Object3D[] = [];
    scene.traverse((o) => {
      if (!o.visible) { shown.push({ o, s: o.scale.clone() }); o.visible = true; o.scale.multiplyScalar(1e-5); }
      if (o.frustumCulled) { culled.push(o); o.frustumCulled = false; }
    });
    try { pipeline.render(); } catch (e) { console.warn('prewarm', e); }
    for (const { o, s } of shown) { o.visible = false; o.scale.copy(s); }
    for (const o of culled) o.frustumCulled = true;
  };
  const prewarm = () => {
    warmFrames = [1, 60];
    // ground zones get their mesh when first made (first fire trail, first pillar...): make one of each, far below
    // the world and short-lived, so they are part of the warm-up frame too
    (['fire', 'water', 'shock', 'charged', 'steam', 'wind', 'pillar', 'rubble', 'mud'] as const).forEach((k, i) => game?.zones.add({ k, x: 5000 + i * 40, y: -500, z: 5000, r: 1, life: 0.6 }));
    game?.drops.warm();
  };
  const play = button('Play', () => {
    me.name = nameInput.value.trim().slice(0, 16) || 'Player';
    localStorage.setItem('player', JSON.stringify({ name: me.name, el: me.el }));
    net.updateMe({ name: me.name, el: me.el, color: me.color });
    start.remove();
    if (!game) { game = new Game(scene, camera, canvas, net, world, ui, me.el as El); prewarm(); }
    lock();
  });
  const startCard = start.querySelector('.card') as HTMLDivElement;
  const gear = button('Settings', () => { startCard.replaceWith(settingsPanel(() => { start.querySelector('.settings')!.replaceWith(startCard); })); });
  gear.className = 'ghost';
  const btnRow = document.createElement('div');
  btnRow.className = 'btn-row';
  btnRow.append(play, gear);
  startCard.append(btnRow);
  nameInput.addEventListener('keydown', (e) => { if (e.key === 'Enter') play.click(); });
  ui.append(start);
  // Raw mouse input (no Windows pointer acceleration), so sensitivity is the same on every PC.
  // Falls back to a normal lock where the browser doesn't support it.
  const lock = () => {
    const req = canvas.requestPointerLock as unknown as (o?: { unadjustedMovement?: boolean }) => Promise<void> | undefined;
    let p: Promise<void> | undefined;
    try { p = req.call(canvas, { unadjustedMovement: true }); } catch { p = undefined; }
    p?.catch?.(() => { (canvas.requestPointerLock() as unknown as Promise<void> | undefined)?.catch?.(() => {}); });
  };
  canvas.addEventListener('click', () => { if (!start.isConnected && !pause.isConnected) lock(); });

  // Pause menu: Esc releases the mouse and opens this; Resume captures it again.
  const pause = document.createElement('div');
  pause.className = 'start pause';
  const pauseCard = document.createElement('div');
  pauseCard.className = 'card panel';
  pauseCard.innerHTML = `<h1>Paused</h1><p class="muted pause-note"></p><div class="perk-list"></div>`;
  // Your perks this run, with what each does (the HUD only has room for the icons).
  const fillPerks = () => {
    const box = pauseCard.querySelector('.perk-list') as HTMLElement;
    const list = game?.perkSummary() ?? [];
    box.style.setProperty('--el', '#' + INFO[(me.el as El)].color.toString(16).padStart(6, '0'));
    box.innerHTML = list.length ? '<h3>Your perks</h3>' + list.map((p) => `<div class="perk-row"><div class="perk perk-${p.id} ${p.kind}">${p.glyph}${p.stacks > 1 ? `<i class="n">${p.stacks}</i>` : ''}</div><div><b>${esc(p.name)}${p.stacks > 1 ? ` x${p.stacks}` : ''}</b> <span>${esc(p.desc)}</span></div></div>`).join('') : '';
  };
  const openPause = () => { fillPerks(); (pause.querySelector('.pause-note') as HTMLElement).textContent = net.peers.size ? 'Friends are playing, so the game keeps running.' : 'The game is paused.'; ui.append(pause); };
  const resume = button('Resume', () => { pause.remove(); lock(); });
  const openSet = button('Settings', () => { pauseCard.replaceWith(settingsPanel(() => { pause.querySelector('.settings')!.replaceWith(pauseCard); })); });
  openSet.className = 'ghost';
  const invite = button('Copy invite link', () => { void navigator.clipboard?.writeText(location.href); toast('Invite link copied'); });
  invite.className = 'ghost';
  // Back to lobby: reload into the start screen in the same room, so you can pick another hero.
  const toLobby = button('Change hero (back to lobby)', () => location.reload());
  toLobby.className = 'ghost';
  // Restart: the host sends everyone back to the start of the level with fresh heroes.
  const restart = button('Restart level', () => { if (game?.isHost()) { game.restart(); pause.remove(); lock(); toast('Level restarted'); } else toast('Only the host can restart the level'); });
  restart.className = 'ghost';
  const pRow = document.createElement('div');
  pRow.className = 'btn-col';
  pRow.append(resume, toLobby, restart, openSet, invite);
  pauseCard.append(pRow);
  pause.append(pauseCard);
  document.addEventListener('pointerlockchange', () => {
    if (document.pointerLockElement === canvas) pause.remove();
    else if (game && !start.isConnected && !testMode) openPause();
  });
  addEventListener('keydown', (e) => { if (e.code === 'KeyR' && game?.run.phase === 'victory') game.restart(); });

  const help = document.createElement('div');
  help.className = 'help muted';
  help.textContent = 'Click to capture the mouse · Esc for menu and settings · F3 performance';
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
  const idle = new THREE.Vector3(0, 0, 0);
  let lastErr = -1e9;
  renderer.setAnimationLoop((now: number) => {
    timer.update(now);
    const rawDt = timer.getDelta();
    perf.frame(rawDt * 1000, now);
    const dt = Math.min(rawDt, 1 / 20);

    if (game) {
      // A bug in one frame must never freeze the game for everyone: log it and keep running.
      // Playing alone, the menu really pauses the game; with friends it keeps running.
      const frozen = pause.isConnected && net.peers.size === 0;
      if (!frozen) try { game.update(dt, testMode || document.pointerLockElement === canvas); } catch (err) { if (now - lastErr > 2000) { lastErr = now; console.error(err); } }
      world.update(dt, game.player.pos);
      sendAcc += dt;
      if (sendAcc >= 1 / 20) { sendAcc = 0; net.broadcast(game.player.state()); }
    } else {
      // Title camera: slow drift over the islands toward the storm spire.
      const t = now / 1000;
      camera.position.set(Math.sin(t * 0.05) * 30, 14 + Math.sin(t * 0.1) * 2, 30);
      camera.lookAt(0, 4, -120);
      world.update(dt, idle);
    }

    // Every 3 s, nudge resolution to hold 100+ FPS (only when it clearly helps).
    scaleCheck += rawDt;
    if (scaleCheck > 3) {
      scaleCheck = 0;
      const target = targetScale();
      if (settings.quality !== 'auto') { /* fixed quality */ }
      else if (perf.fps < 100 && renderScale > 0.6) { renderScale = Math.max(0.6, renderScale - 0.1); resize(); }
      else if (perf.fps > 135 && renderScale < target) { renderScale = Math.min(target, renderScale + 0.1); resize(); }
    }

    if (warmFrames.length && --warmFrames[0] <= 0) { warmFrames.shift(); prewarmRender(); } else pipeline.render();
  });

  (window as unknown as Record<string, unknown>).dbg = { renderer, scene, camera, net, perf, game: () => game, pause: openPause };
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
