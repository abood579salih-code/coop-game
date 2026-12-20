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
import { TitleScreen, copyInvite, drawPartyHud } from './ui/lobby';
import { UI_ICON } from './ui/icons';
import './style.css';
import '@fontsource/barlow-condensed/latin-600.css';
import '@fontsource/barlow-condensed/latin-700-italic.css';
import '@fontsource/barlow-condensed/latin-800-italic.css';
import '@fontsource/barlow/latin-400.css';
import '@fontsource/barlow/latin-600.css';
import './ui/ui.css';
import { moveBookHtml } from './game/movebook';
import { COMBOS } from './game/kits/combos';
import { TRANSFORMERS } from './game/kits/mods';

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

  // In-game party list (top left, only with friends); the title screen has its own party cards.
  const partyHud = document.createElement('div');
  partyHud.className = 'party-hud';
  let title: TitleScreen | null = null;
  net.onChange = () => { title?.refresh(); drawPartyHud(partyHud, net); };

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

  // Title screen: hero select with the heroes on stage, party, Play.
  title = new TitleScreen(ui, net, me, scene, camera, BUILD);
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
  const play = () => {
    if (!title) return;
    me.name = title.name || 'Player';
    localStorage.setItem('player', JSON.stringify({ name: me.name, el: me.el }));
    net.updateMe({ name: me.name, el: me.el, color: me.color });
    title.close(); title = null;
    ui.append(partyHud); drawPartyHud(partyHud, net);
    if (!game) { game = new Game(scene, camera, canvas, net, world, ui, me.el as El); prewarm(); }
    lock();
  };
  title.onPlay = play;
  title.onSettings = () => {
    title?.setMenuVisible(false);
    const panel = settingsPanel(() => { panel.remove(); title?.setMenuVisible(true); });
    panel.classList.add('glass', 'settings-float');
    ui.append(panel);
  };
  // Raw mouse input (no Windows pointer acceleration), so sensitivity is the same on every PC.
  // Falls back to a normal lock where the browser doesn't support it.
  const lock = () => {
    const req = canvas.requestPointerLock as unknown as (o?: { unadjustedMovement?: boolean }) => Promise<void> | undefined;
    let p: Promise<void> | undefined;
    try { p = req.call(canvas, { unadjustedMovement: true }); } catch { p = undefined; }
    p?.catch?.(() => { (canvas.requestPointerLock() as unknown as Promise<void> | undefined)?.catch?.(() => {}); });
  };
  canvas.addEventListener('click', () => { if (!title && !pause.isConnected) lock(); });

  // Pause menu: Esc releases the mouse and opens this; Resume captures it again.
  const pause = document.createElement('div');
  pause.className = 'pause-screen';
  const pauseCard = document.createElement('div');
  pauseCard.className = 'pause-menu';
  pauseCard.innerHTML = `<div class="pm-head"><h1>Paused</h1><p class="pause-note"></p></div><div class="pm-items"></div><div class="pm-room"></div>`;
  const pauseSide = document.createElement('div');
  pauseSide.className = 'pause-side';
  pauseSide.innerHTML = `<div class="pause-cols"><div class="perk-list glass"></div><div class="move-book glass"></div></div>`;
  // Your perks this run, with what each does (the HUD only has room for the icons).
  const fillPerks = () => {
    const box = pauseSide.querySelector('.perk-list') as HTMLElement;
    const list = game?.perkSummary() ?? [];
    box.style.setProperty('--el', '#' + INFO[(me.el as El)].color.toString(16).padStart(6, '0'));
    const book = pauseSide.querySelector('.move-book') as HTMLElement;
    book.style.setProperty('--el', '#' + INFO[(me.el as El)].color.toString(16).padStart(6, '0'));
    book.innerHTML = game ? moveBookHtml(game.combat.el) : '';
    box.innerHTML = list.length ? '<h3>Your perks</h3>' + list.map((p) => `<div class="perk-row"><div class="perk perk-${p.id} ${p.kind}">${p.glyph}${p.stacks > 1 ? `<i class="n">${p.stacks}</i>` : ''}</div><div><b>${esc(p.name)}${p.stacks > 1 ? ` x${p.stacks}` : ''}</b> <span>${esc(p.desc)}</span></div></div>`).join('') : '';
  };
  const openPause = () => {
    fillPerks();
    pause.style.setProperty('--el', '#' + INFO[(me.el as El)].color.toString(16).padStart(6, '0'));
    (pause.querySelector('.pause-note') as HTMLElement).textContent = net.peers.size ? 'Friends are still playing' : 'Game paused';
    (pause.querySelector('.pm-room') as HTMLElement).innerHTML = `Room <b>${esc(net.code)}</b> &middot; ${net.peers.size + 1}/4`;
    ui.append(pause);
  };
  const item = (label: string, fn: () => void, cls = '') => { const b = button(label, fn); b.className = 'pm-item ' + cls; return b; };
  const resume = item('Resume', () => { pause.remove(); lock(); }, 'primary');
  const openSet = item('Settings', () => {
    const panel = settingsPanel(() => { panel.replaceWith(pauseCard); pauseSide.style.display = ''; });
    panel.classList.add('glass');
    pauseCard.replaceWith(panel); pauseSide.style.display = 'none';
  });
  const invite = item('Invite friends', () => void copyInvite());
  invite.innerHTML = `${UI_ICON.link}<span>Invite friends</span>`;
  // Back to lobby: reload into the start screen in the same room, so you can pick another hero.
  const toLobby = item('Change hero', () => location.reload());
  // Restart: the host sends everyone back to the start of the level with fresh heroes.
  const restart = item('Restart level', () => { if (game?.isHost()) { game.restart(); pause.remove(); lock(); toast('Level restarted'); } else toast('Only the host can restart the level'); });
  (pauseCard.querySelector('.pm-items') as HTMLElement).append(resume, openSet, toLobby, restart, invite);
  pause.append(pauseCard, pauseSide);
  document.addEventListener('pointerlockchange', () => {
    if (document.pointerLockElement === canvas) pause.remove();
    else if (game && !title && !testMode) openPause();
  });
  addEventListener('keydown', (e) => { if (e.code === 'KeyR' && game?.run.phase === 'victory') game.restart(); });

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
      title?.update(dt);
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

  // registries are exposed so automated tests can add sample combos / transformers at runtime
  (window as unknown as Record<string, unknown>).dbg = { renderer, scene, camera, net, perf, game: () => game, pause: openPause, combos: COMBOS, transformers: TRANSFORMERS };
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
