import * as THREE from 'three/webgpu';
import { pass, renderOutput } from 'three/tsl';
import { bloom } from 'three/addons/tsl/display/BloomNode.js';
import { fxaa } from 'three/addons/tsl/display/FXAANode.js';
import { grade } from './env/grade';
import { buildWorld } from './world';
import { Game } from './game/game';
import { createHero, preloadHeroes } from './game/heroes';
import { El, ELEMENTS, INFO } from './game/elements';
import { describeMismatch, Net, roomFromUrl } from './net';
import { DynRes, Perf, button, toast } from './perf';
import { BUILD, watchForUpdates } from './version';
import { onSettings, settings, settingsPanel } from './settings';
import { TitleScreen, copyInvite, drawPartyHud } from './ui/lobby';
import { UI_ICON } from './ui/icons';
import { loading } from './ui/loading';
import './style.css';
import '@fontsource/barlow-condensed/latin-600.css';
import '@fontsource/barlow-condensed/latin-700-italic.css';
import '@fontsource/barlow-condensed/latin-800-italic.css';
import '@fontsource/barlow/latin-400.css';
import '@fontsource/barlow/latin-600.css';
import './ui/ui.css';
import { moveBookHtml } from './game/movebook';
import { HeroInfo } from './ui/heroinfo';
import { COMBOS } from './game/kits/combos';
import { TRANSFORMERS } from './game/kits/mods';
import { profile, type SavedRun } from './game/profile';
import { ISLANDS } from './game/level';
import { talents, type TalentNode } from './game/talents';

const ui = document.getElementById('ui')!;

const canvas = document.getElementById('game') as HTMLCanvasElement;

/** Startup phase marks (ms since navigation), shown in the perf report. */
const startup: Record<string, number> = {};
const mark = (name: string) => { startup[name] = Math.round(performance.now()); };
const nextFrame = () => new Promise<void>((r) => requestAnimationFrame(() => r()));

async function main(): Promise<void> {
  mark('script');
  const testMode = new URL(location.href).searchParams.has('test'); // automated screenshots: act as if the mouse is captured
  const forceWebGL = new URL(location.href).searchParams.has('webgl'); // escape hatch for odd drivers
  await loading.step(0.3, 'Starting graphics');
  const renderer = new THREE.WebGPURenderer({ canvas, antialias: false, powerPreference: 'high-performance', forceWebGL });
  await renderer.init();
  renderer.shadowMap.enabled = true;
  renderer.shadowMap.type = THREE.PCFShadowMap;
  renderer.toneMapping = THREE.ACESFilmicToneMapping;
  renderer.toneMappingExposure = 1.0;
  const backend = (renderer.backend as { isWebGPUBackend?: boolean }).isWebGPUBackend ? 'WebGPU' : 'WebGL2 (fallback)';
  mark('renderer');
  // Count GPU pipeline builds. "sync" ones are built inside a frame and stall it (on Windows a D3D12 compile can
  // freeze the whole tab for 50-300 ms); "async" ones come from compileAsync and build in the background.
  const pipes = { sync: 0, async: 0, recent: [] as string[] };
  {
    type RO = { object?: THREE.Object3D; material?: THREE.Material };
    const be = renderer.backend as unknown as { createRenderPipeline: (ro: RO, p: unknown[] | null) => void };
    const orig = be.createRenderPipeline.bind(be);
    be.createRenderPipeline = (ro, p) => {
      if (p) { pipes.async++; return orig(ro, p); }
      pipes.sync++;
      const t = performance.now();
      orig(ro, p);
      if (pipes.recent.length >= 200) pipes.recent.shift();
      const o = ro.object as THREE.Mesh | undefined;
      pipes.recent.push(`${Math.round(t)} +${Math.round(performance.now() - t)}ms ${o?.type ?? '?'}:${o?.name || '-'} ${o?.geometry?.type ?? ''} ${ro.material?.type ?? '?'}:${ro.material?.name || '-'}`);
    };
  }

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

  await loading.step(0.4, 'Shaping the valley');
  const heroesLoaded = preloadHeroes();
  const world = buildWorld(scene);
  mark('world');
  await loading.step(0.6, 'Waking the heroes');
  await heroesLoaded;
  await loading.step(0.75, 'Preparing effects');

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
    // Detail: Low drops the glow, thins grass to a third and halves shadow resolution; Medium sits between.
    const wantBloom = settings.bloom && settings.detail !== 'low';
    if (bloomOn !== wantBloom) { bloomOn = wantBloom; pipeline.outputNode = bloomOn ? outBloom : outPlain; pipeline.needsUpdate = true; }
    world.setDetail(settings.detail === 'high' ? 1 : settings.detail === 'medium' ? 0.6 : 0.35, settings.detail === 'high' ? 2048 : settings.detail === 'medium' ? 1536 : 1024);
    scene.traverse((o) => { if ((o as THREE.DirectionalLight).isDirectionalLight && !o.userData.noShadow) o.castShadow = settings.shadows; });
    const t = targetScale(); if (settings.quality !== 'auto' && renderScale !== t) { renderScale = t; resize(); }
    else if (settings.quality === 'auto' && renderScale > t) { renderScale = t; resize(); }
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
  net.onChange = () => {
    title?.refresh(); drawPartyHud(partyHud, net);
    if (metaButtons.isConnected) drawMetaButtons(); // Continue is solo only
    // a friend joined mid-game with an element nobody had: build their effects in the background now
    if (game && warmPeerKits()) void warm(() => queueWarm());
  };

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
  await loading.step(0.85, 'Dressing the heroes');
  title = new TitleScreen(ui, net, me, scene, camera, BUILD);
  await title.ready;
  /**
   * Build every GPU pipeline before it is needed. WebGPU builds a pipeline the first time an object is drawn, and
   * on Windows (D3D12) each one can stall the whole tab for 50-300 ms: the first Cutter, first hit, first dust
   * puff... each froze the game, and the lobby froze while the valley's shaders were built. So:
   *  1. compileScene(): compileAsync over everything, hidden pooled objects included, against the scene pass's
   *     target: built in the background while the menu / entry veil stays responsive;
   *  2. warm-up frames: every pooled object shown shrunk to nothing and drawn through the real pipeline (shadow
   *     map and post too), a few shadow casters per frame: builds what compileAsync can't (shadow-map variants).
   * Lobby: before the stage fades in. Game: behind the entry veil, again 2.5 s later for lazily made things, and
   * when a friend joins with a new element.
   */
  /** Warm-up frames to draw, each after `wait` frames; `casters` limits what draws into the shadow map. */
  const warmFrames: { wait: number; casters: THREE.Object3D[] | null }[] = [];
  const queueWarm = (wait = 1, casters: THREE.Object3D[] | null = null) => { warmFrames.push({ wait, casters }); };
  const afterWarm: (() => void)[] = [];
  const sun = scene.getObjectByName('sun') as THREE.DirectionalLight | undefined;
  const STAGE_LAYER = 30;
  /**
   * Build pipelines in the background (compileAsync -> createRenderPipelineAsync on WebGPU, parallel shader compile
   * on WebGL), so the browser keeps drawing and taking clicks while shaders compile. Hidden pooled objects are shown
   * for the moment the render list is collected (synchronously, inside the compileAsync call) and hidden again
   * before anything is drawn. Compiled against the scene pass's render target, so the pipelines match the real
   * frame. Runs are chained: one at a time.
   */
  let warmChain: Promise<void> = Promise.resolve();
  const compileScene = async (): Promise<void> => {
    const shown: THREE.Object3D[] = [];
    const culled: THREE.Object3D[] = [];
    scene.traverse((o) => {
      if (!o.visible) { shown.push(o); o.visible = true; }
      if (o.frustumCulled) { culled.push(o); o.frustumCulled = false; }
    });
    const rt = renderer.getRenderTarget(), mrt = renderer.getMRT(), tm = renderer.toneMapping, cs = renderer.outputColorSpace;
    let job: Promise<void> = Promise.resolve();
    try {
      renderer.setRenderTarget((scenePass as unknown as { renderTarget: THREE.RenderTarget }).renderTarget);
      renderer.setMRT(null);
      renderer.toneMapping = THREE.NoToneMapping; // as RenderPipeline sets them while the scene pass draws
      renderer.outputColorSpace = THREE.ColorManagement.workingColorSpace;
      job = renderer.compileAsync(scene, camera); // collects the render list synchronously, then yields
    } catch (e) { console.warn('warm', e); }
    finally {
      renderer.setRenderTarget(rt); renderer.setMRT(mrt); renderer.toneMapping = tm; renderer.outputColorSpace = cs;
      for (const o of shown) o.visible = false;
      for (const o of culled) o.frustumCulled = true;
    }
    pipes.recent.push(`${Math.round(performance.now())} warm start`);
    try { await job; } catch (e) { console.warn('warm', e); }
    pipes.recent.push(`${Math.round(performance.now())} warm end`);
    renderer.setRenderTarget(rt); // compileAsync leaves the last item's target bound
  };
  const warm = (then?: () => void): Promise<void> => (warmChain = warmChain.then(compileScene).then(() => then?.()));
  const prewarmRender = (casters: THREE.Object3D[] | null) => {
    const shown: { o: THREE.Object3D; s: THREE.Vector3 }[] = [];
    const culled: THREE.Object3D[] = [];
    scene.traverse((o) => {
      if (!o.visible) { shown.push({ o, s: o.scale.clone() }); o.visible = true; o.scale.multiplyScalar(1e-5); }
      if (o.frustumCulled) { culled.push(o); o.frustumCulled = false; }
    });
    // staged shadows: the shadow camera sees only a spare layer, enabled on this frame's few casters
    const shadowMask = sun?.shadow.camera.layers.mask ?? 0;
    if (casters && sun) { sun.shadow.camera.layers.set(STAGE_LAYER); for (const o of casters) o.layers.enable(STAGE_LAYER); }
    try { pipeline.render(); } catch (e) { console.warn('prewarm', e); }
    if (casters && sun) { sun.shadow.camera.layers.mask = shadowMask; for (const o of casters) o.layers.disable(STAGE_LAYER); }
    for (const { o, s } of shown) { o.visible = false; o.scale.copy(s); }
    for (const o of culled) o.frustumCulled = true;
  };
  /**
   * Shadow-map pipelines can't be built in the background (three swaps the material per caster inside the shadow
   * pass), so before the one full warm frame they are built a few per frame, one caster of each kind at a time.
   */
  const stagedKeys = new Set<string>();
  const queueShadowStages = (perFrame = 3) => {
    if (!sun) return;
    const reps = new Map<string, THREE.Object3D>();
    scene.traverse((o) => {
      const m = o as THREE.Mesh;
      if (!m.castShadow || !m.material || !m.geometry) return;
      const mats = Array.isArray(m.material) ? m.material : [m.material];
      const key = `${o.type}|${mats.map((x) => x.uuid).join(',')}|${Object.keys(m.geometry.attributes).join(',')}`;
      if (!stagedKeys.has(key)) { stagedKeys.add(key); reps.set(key, o); }
    });
    const list = [...reps.values()];
    for (let i = 0; i < list.length; i += perFrame) queueWarm(1, list.slice(i, i + perFrame));
  };
  /** Other players' kits draw their effects; make them (and their pipelines) before a friend's first cast. */
  const warmedKits = new Set<number>();
  const warmPeerKits = (): boolean => {
    if (!game) return false;
    let made = false;
    for (const p of net.peers.values()) {
      const el = p.hello?.el;
      if (el == null || el === me.el || warmedKits.has(el)) continue;
      warmedKits.add(el); made = true;
      // an unknown tag draws nothing, but creates that element's remote kit (pools, meshes, materials)
      try { game.combat.showRemote({ k: 'k', e: el, t: '', d: [] } as unknown as Parameters<Game['combat']['showRemote']>[0]); } catch (e) { console.warn(e); }
    }
    return made;
  };
  const prewarm = () => {
    warmPeerKits();
    // ground zones get their mesh when first made (first fire trail, first pillar...): make one of each, far below
    // the world and short-lived, so they are part of the warm-up frame too
    (['fire', 'water', 'shock', 'charged', 'steam', 'wind', 'pillar', 'rubble', 'mud'] as const).forEach((k, i) => game?.zones.add({ k, x: 5000 + i * 40, y: -500, z: 5000, r: 1, life: 0.6 }));
    game?.drops.warm();
    // Background compile of everything the game just created (behind the entry veil, the game waits for it,
    // at most a few seconds), then one shrunk-render frame for the leftovers (shadow-map variants); again a
    // little later, in the background, for things the kits create lazily.
    const done = warm();
    void Promise.race([done, new Promise((r) => setTimeout(r, 4000))]).then(() => {
      queueShadowStages();
      queueWarm();
      entering = 'warmframe';
      void loading.step(0.85, 'Almost there');
    });
    setTimeout(() => void warm(() => queueWarm()), 2500);
  };
  /** Play -> a short veil while the game is built and its shaders compile, so the first frames never hitch. */
  let entering: 'build' | 'compiling' | 'warmframe' | null = null;
  const enterGame = async () => {
    entering = 'build';
    await loading.show('Entering the valley');
    await nextFrame(); await nextFrame(); // the loading screen is up before the (blocking) build
    mark('playClicked');
    game = new Game(scene, camera, canvas, net, world, ui, me.el as El);
    if (resumeWith) { if (!game.resume(resumeWith)) toast('Could not continue the saved run'); resumeWith = null; }
    mark('gameBuilt');
    entering = 'compiling';
    void loading.step(0.4, 'Warming up effects');
    prewarm();
  };
  const enterDone = () => {
    entering = null;
    mark('gameVisible');
    loading.done();
  };
  const play = () => {
    if (!title) return;
    me.name = title.name || 'Player';
    localStorage.setItem('player', JSON.stringify({ name: me.name, el: me.el }));
    net.updateMe({ name: me.name, el: me.el, color: me.color });
    title.close(); title = null;
    ui.append(partyHud); drawPartyHud(partyHud, net);
    metaButtons.remove();
    // the game and its effects take a moment to build: enterGame covers it with the loading screen until warmed up
    if (!game && !entering) void enterGame();
    lock();
  };
  title.onPlay = () => { resumeWith = null; play(); };

  // ---- Saved progress: continue a solo run, talents (fallback screens; the UI thread replaces them) ----
  let resumeWith: SavedRun | null = null;
  /** Title screen: continue the saved solo run (only when nobody else is in the room: co-op runs aren't resumable). */
  const continueRun = (): boolean => {
    const r = profile.savedRun();
    if (!r || !title || game || entering) return false;
    if (net.peers.size) { toast('Saved runs are solo only: continue it when you are alone in the room'); return false; }
    me.el = r.el; me.color = INFO[r.el].color;
    resumeWith = r;
    play();
    return true;
  };
  const metaButtons = document.createElement('div');
  metaButtons.className = 'meta-fallback';
  metaButtons.style.cssText = 'display:flex;gap:8px;justify-content:flex-end';
  const drawMetaButtons = () => {
    const r = profile.savedRun();
    metaButtons.replaceChildren();
    if (r && !net.peers.size) {
      const b = button(`Continue run: ${INFO[r.el].name}, ${ISLANDS[r.checkpoint]?.name ?? 'island ' + r.checkpoint}`, () => continueRun());
      b.className = 'ghost meta-continue';
      metaButtons.append(b);
    }
    const t = button(`Talents (${profile.shards} Shards)`, () => openTalents());
    t.className = 'ghost meta-talents';
    metaButtons.append(t);
  };
  const placeMetaButtons = () => {
    const host = document.querySelector('.ts-actions');
    if (host && title) { drawMetaButtons(); host.prepend(metaButtons); }
  };
  placeMetaButtons();
  profile.onChange(() => { if (metaButtons.isConnected) drawMetaButtons(); });

  /** Minimal talent tree: a plain list with Buy buttons (Core + one element; the UI thread builds the real screen). */
  let talentTab: El | 'core' = me.el as El;
  const talentPanel = document.createElement('div');
  talentPanel.className = 'talent-fallback glass';
  talentPanel.style.cssText = 'position:fixed;inset:6vh 50% auto auto;transform:translateX(50%);width:min(760px,94vw);max-height:88vh;overflow:auto;z-index:60;padding:18px 20px;border-radius:12px;background:rgba(12,14,22,.94);color:#e8ecf4;font:14px/1.35 Barlow,system-ui,sans-serif';
  const statusText: Record<ReturnType<typeof profile.canBuy>, string> = { ok: 'Buy', owned: 'Owned', locked: 'Locked', poor: 'Need more', unknown: '?' };
  const drawTalents = () => {
    const tabs = (['core', ...ELEMENTS] as (El | 'core')[]).map((t) => `<button class="ghost tl-tab" data-t="${t}" style="${t === talentTab ? 'outline:2px solid #e7a6ff' : ''}">${t === 'core' ? 'Core' : INFO[t].name}</button>`).join(' ');
    const list = talents.list(talentTab);
    const rows = list.map((n: TalentNode) => {
      const st = profile.canBuy(n.id);
      const req = n.requires.map((r) => talents.get(r)?.name ?? r).join(', ');
      return `<div class="tl-row" style="display:flex;gap:12px;align-items:center;padding:7px 0;border-top:1px solid #ffffff1a;opacity:${st === 'locked' ? 0.55 : 1}">
        <div style="flex:1"><b>${esc(n.name)}</b> <small class="muted">${n.kind}${req ? ` &middot; needs ${esc(req)}` : ''}</small><br><span class="muted">${esc(n.desc)}</span></div>
        <button class="${st === 'ok' ? 'primary' : 'ghost'} tl-buy" data-id="${esc(n.id)}" ${st === 'ok' ? '' : 'disabled'} style="min-width:110px">${statusText[st]}${st === 'owned' ? '' : ` &middot; ${n.cost}`}</button></div>`;
    }).join('');
    const starter = talentTab === 'core' ? '' : `<p class="muted">Starts with the ${esc(COMBOS[talentTab].find((c) => c.id === talents.starterCombo(talentTab as El))?.name ?? '')} combo unlocked.</p>`;
    talentPanel.innerHTML = `<div style="display:flex;justify-content:space-between;align-items:center"><h2 style="margin:0">Talents</h2><b style="color:#e7a6ff">${profile.shards} Shards</b></div>
      <p class="muted" style="margin:4px 0 10px">Permanent unlocks, bought with Shards earned by playing. New picks apply from your next run.</p>
      <div style="display:flex;flex-wrap:wrap;gap:6px;margin-bottom:8px">${tabs}</div>${starter}${rows}
      <div style="text-align:right;margin-top:12px"><button class="ghost tl-close">Close</button></div>`;
  };
  talentPanel.addEventListener('click', (e) => {
    const b = (e.target as HTMLElement).closest('button');
    if (!b) return;
    e.stopPropagation();
    if (b.classList.contains('tl-close')) closeTalents();
    else if (b.classList.contains('tl-tab')) { const t = b.dataset.t!; talentTab = t === 'core' ? 'core' : Number(t) as El; drawTalents(); }
    else if (b.classList.contains('tl-buy') && b.dataset.id) { if (profile.buy(b.dataset.id)) toast(`Unlocked ${talents.get(b.dataset.id)?.name ?? ''}`); }
  });
  talentPanel.addEventListener('keydown', (e) => { if (e.key === 'Escape') { e.stopPropagation(); closeTalents(); } });
  let afterTalents: (() => void) | null = null;
  const openTalents = (then?: () => void) => {
    talentTab = me.el as El;
    afterTalents = then ?? null;
    drawTalents(); ui.append(talentPanel);
  };
  const closeTalents = () => { talentPanel.remove(); const f = afterTalents; afterTalents = null; f?.(); };
  profile.onChange(() => { if (talentPanel.isConnected) drawTalents(); });
  /** For the UI thread and tests: the title screen's Continue button calls continueRun(). */
  (window as unknown as Record<string, unknown>).shardborn = { profile, talents, continueRun, savedRun: () => profile.savedRun(), openTalents: () => openTalents() };
  mark('lobby');

  /**
   * Lobby warm-up: the menu is up and clickable right away; the 3D stage fades in once its shaders are built in
   * the background. All five heroes are built too (hidden), so picking one, or a friend joining with one, never
   * compiles in the middle of a frame.
   */
  let stageReady = false;
  let postWarm = true;
  canvas.style.opacity = '0';
  const warmLobby = async () => {
    await nextFrame(); await nextFrame(); // let the menu paint first
    const spare = new THREE.Group();
    try {
      const heroes = await Promise.all(ELEMENTS.map((el) => createHero(el)));
      for (const h of heroes) if (h) spare.add(h.root);
    } catch (e) { console.warn(e); }
    spare.visible = false;
    scene.add(spare);
    mark('heroes');
    await warm();
    mark('stageCompiled');
    // the spare heroes stay (hidden) through the warm-up frames for their shadow variants, then are dropped;
    // pipelines stay cached (keyed by shader)
    afterWarm.push(() => scene.remove(spare));
    // frames with every pooled object shown: build what the background compile can't (shadow-map variants,
    // whose material three swaps per caster inside the shadow pass, and the post passes)
    queueShadowStages();
    queueWarm();
    stageReady = true;
  };
  void warmLobby();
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
  // Hold F1 (rebindable): hero info slides up from the bottom while you keep playing.
  new HeroInfo(ui, () => (game && !title && !pause.isConnected ? { el: game.combat.el, perks: game.perkSummary() } : null));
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
  const openTal = item('Talents', () => { pauseCard.style.display = 'none'; pauseSide.style.display = 'none'; openTalents(() => { pauseCard.style.display = ''; pauseSide.style.display = ''; fillPerks(); }); });
  const invite = item('Invite friends', () => void copyInvite());
  invite.innerHTML = `${UI_ICON.link}<span>Invite friends</span>`;
  // Back to lobby: reload into the start screen in the same room, so you can pick another hero.
  const toLobby = item('Change hero', () => location.reload());
  // Restart: the host sends everyone back to the start of the level with fresh heroes.
  const restart = item('Restart level', () => { if (game?.isHost()) { game.restart(); pause.remove(); lock(); toast('Level restarted'); } else toast('Only the host can restart the level'); });
  (pauseCard.querySelector('.pm-items') as HTMLElement).append(resume, openSet, openTal, toLobby, restart, invite);
  pause.append(pauseCard, pauseSide);
  document.addEventListener('pointerlockchange', () => {
    if (document.pointerLockElement === canvas) pause.remove();
    else if (game && !title && !testMode) openPause();
  });
  addEventListener('keydown', (e) => { if (e.code === 'KeyR' && game?.run.phase === 'victory') game.restart(); });

  // Performance log
  const perfCtx = {
    backend,
    gpu: 'unknown',
    peers: () => net.peers.size,
    pingMs: () => net.avgPing(),
    drawCalls: () => renderer.info.render.drawCalls,
    triangles: () => renderer.info.render.triangles,
    renderScale: () => renderScale,
    pipelines: () => ({ sync: pipes.sync, async: pipes.async }),
    startup,
  };
  const perf = new Perf(perfCtx, ui);
  void gpuName().then((g) => { perfCtx.gpu = g; });
  if (new URL(location.href).searchParams.has('perf')) perf.toggle(true);

  // Main loop
  const timer = new THREE.Timer();
  let sendAcc = 0;
  const dynRes = new DynRes();
  let revealed = false;
  let skipStats = 0;
  const idle = new THREE.Vector3(0, 0, 0);
  let lastErr = -1e9;
  renderer.setAnimationLoop((now: number) => {
    const t0 = performance.now();
    timer.update(now);
    const rawDt = timer.getDelta();
    const dt = Math.min(rawDt, 1 / 20);

    if (entering === 'build' || entering === 'compiling') return; // behind the entry veil: wait for shaders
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
    const t1 = performance.now();

    // Until the lobby stage is compiled nothing 3D is drawn (the menu is already up): these frames also tell
    // us the display's refresh rate.
    if (!stageReady && !game) {
      if (postWarm) {
        // one frame of post-processing over an empty view (the camera sees only a spare layer): builds the
        // bloom / grade / FXAA passes while the scene compiles in the background
        postWarm = false;
        const mask = camera.layers.mask;
        camera.layers.set(STAGE_LAYER);
        try { pipeline.render(); } catch (e) { console.warn('post warm', e); }
        camera.layers.mask = mask;
      } else dynRes.idleFrame(rawDt * 1000);
      return;
    }
    if (renderer.getRenderTarget() !== null) renderer.setRenderTarget(null); // a background compile may leave one bound
    const warmFrame = warmFrames.length > 0 && --warmFrames[0].wait <= 0;
    if (warmFrame) {
      prewarmRender(warmFrames.shift()!.casters);
      if (!warmFrames.length) for (const fn of afterWarm.splice(0)) fn();
      if (entering === 'warmframe' && !warmFrames.length) enterDone();
    } else pipeline.render();
    const t2 = performance.now();
    if (!revealed && !warmFrame && !warmFrames.length) {
      revealed = true;
      canvas.style.transition = 'opacity 0.5s ease-out';
      requestAnimationFrame(() => { canvas.style.opacity = ''; });
      mark('stageVisible');
      if (!game) loading.done();
    }
    // a warm-up frame is slow on purpose: keep it (and the interval it causes) out of the stats
    if (warmFrame) skipStats = 2;
    if (skipStats > 0) { skipStats--; return; }
    perf.frame(rawDt * 1000, now);
    perf.cpu(t1 - t0, t2 - t1);
    // Resolution follows the frame rate in Auto quality (see DynRes).
    if (settings.quality === 'auto') {
      const max = targetScale(), min = Math.min(max, 0.6);
      const next = dynRes.frame(rawDt * 1000, t2 - t0, rawDt, renderScale, min, max);
      if (next !== null && Math.abs(next - renderScale) > 0.001) { renderScale = next; resize(); }
    }
  });

  // registries are exposed so automated tests can add sample combos / transformers at runtime
  (window as unknown as Record<string, unknown>).dbg = { renderer, scene, camera, net, perf, pipes, startup, game: () => game, pause: openPause, combos: COMBOS, transformers: TRANSFORMERS };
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
  loading.fail();
  console.error(err);
  ui.innerHTML = `<div class="start"><div class="card panel"><h1>Could not start</h1><p>${esc(String(err?.message ?? err))}</p><p class="muted">Use a recent Chrome or Edge. Build ${BUILD}</p></div></div>`;
});
