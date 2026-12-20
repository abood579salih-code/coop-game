import * as THREE from 'three/webgpu';
import { audio } from './audio';
import { pass, renderOutput } from 'three/tsl';
import { bloom } from 'three/addons/tsl/display/BloomNode.js';
import { fxaa } from 'three/addons/tsl/display/FXAANode.js';
import { grade } from './env/grade';
import { buildWorldAsync } from './world';
import { Game } from './game/game';
import { createHero, preloadHeroes } from './game/heroes';
import { El, ELEMENTS, INFO } from './game/elements';
import { describeMismatch, Net, roomFromUrl } from './net';
import { DynRes, Perf, button, gpuGuess, gpuWarning, showWarning, toast, yieldMain } from './perf';
import { SkyBaker } from './render/skybake';
import { BUILD, watchForUpdates } from './version';
import { changed, onSettings, PRESETS, settings, settingsPanel, tier, TIERS } from './settings';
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
import { TalentScreen } from './ui/talents';
import { VictoryScreen } from './ui/victory';
import { openHeroPick } from './ui/heropick';
import { confirmBox } from './ui/confirm';
import { COMBOS } from './game/kits/combos';
import { TRANSFORMERS } from './game/kits/mods';
import { profile, type SavedRun } from './game/profile';
import { ISLANDS } from './game/level';
import { talents } from './game/talents';
import { cloud } from './cloud'; // cloud save (p3-save)
import { backup } from './backup'; // backup file (p3-save)

const ui = document.getElementById('ui')!;

const canvas = document.getElementById('game') as HTMLCanvasElement;

/** Startup phase marks (ms since navigation), shown in the perf report. */
const startup: Record<string, number> = {};
const mark = (name: string) => { startup[name] = Math.round(performance.now()); performance.mark('sb:' + name); };
let perfRef: Perf | null = null;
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
  const isWebGPU = !!(renderer.backend as { isWebGPUBackend?: boolean }).isWebGPUBackend;
  const backend = isWebGPU ? 'WebGPU' : 'WebGL2 (fallback)';
  // Graphics preset for Auto: remembered from last time, else a first guess from the GPU's name
  const gpu = await gpuGuess(isWebGPU, isWebGPU ? undefined : (renderer.backend as unknown as { gl: WebGL2RenderingContext }).gl);
  if (!settings.autoTier) settings.autoTier = gpu.tier;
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

  // Resolution: the preset's top scale; in Auto it moves within the preset's range to hold the frame rate (DynRes).
  let renderScale = PRESETS[tier()].scaleMax();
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
  const world = await buildWorldAsync(scene);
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
  const skyBake = new SkyBaker(renderer, scene);
  let fpsCorner: boolean | null = null;
  onSettings(() => {
    // The graphics preset sets glow, grass density, shadow resolution, the sky (live or baked) and the resolution range.
    const P = PRESETS[tier()];
    const wantBloom = settings.bloom && P.bloom;
    if (bloomOn !== wantBloom) { bloomOn = wantBloom; pipeline.outputNode = bloomOn ? outBloom : outPlain; pipeline.needsUpdate = true; }
    world.setDetail(P.grass, P.shadowSize);
    skyBake.enabled = !P.liveSky;
    scene.traverse((o) => { if ((o as THREE.DirectionalLight).isDirectionalLight && !o.userData.noShadow) o.castShadow = settings.shadows; });
    const max = P.scaleMax(), min = Math.min(max, P.scaleMin);
    const want = settings.quality !== 'auto' ? max : Math.min(max, Math.max(min, renderScale));
    if (Math.abs(want - renderScale) > 0.001) { renderScale = want; resize(); }
    if (fpsCorner !== settings.showFps) { fpsCorner = settings.showFps; perfRef?.showCorner(settings.showFps); }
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
  // ---- cloud save (p3-save): follow the saved name; off when cloud-config.ts is empty
  cloud.init(); cloud.mountBadge();
  if (saved?.name && saved.name !== 'Player') void cloud.useName(saved.name);
  ui.addEventListener('change', (e) => { const t = e.target; if (t instanceof HTMLInputElement && t.closest('.pc-name')) void cloud.useName(t.value); });
  // ---- end cloud save
  const net = new Net(roomFromUrl(), me);
  let game: Game | null = null;

  // In-game party list (top left, only with friends); the title screen has its own party cards.
  const partyHud = document.createElement('div');
  partyHud.className = 'party-hud';
  let title: TitleScreen | null = null;
  net.onChange = () => {
    title?.refresh(); drawPartyHud(partyHud, net);
    // a friend joined mid-game with an element nobody had: build their effects in the background now
    if (game && warmPeerKits()) void warm(() => queueFullWarm());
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
  const warmFrames: { wait: number; casters: THREE.Object3D[] | null; inc: Set<THREE.Object3D> | null }[] = [];
  const queueWarm = (wait = 1, casters: THREE.Object3D[] | null = null, inc: Set<THREE.Object3D> | null = null) => { warmFrames.push({ wait, casters, inc }); };
  /** The full warm-up frame (everything drawn once), as one frame per slice of the scene so no frame is huge. */
  const queueFullWarm = () => { for (const inc of sceneBatches(WARM_SLICES)) queueWarm(1, null, inc); };
  const WARM_SLICES = 6;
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
  /**
   * The scene's top-level children in `n` groups of similar size (by drawable count), so the compile and the
   * warm-up frames each cover a slice of the scene instead of everything at once (a long main-thread task).
   * Lights stay in every group: shader variants depend on them.
   */
  const lightHolders = (): Set<THREE.Object3D> => {
    const lit = new Set<THREE.Object3D>();
    for (const c of scene.children) c.traverse((o) => { if ((o as THREE.Light).isLight) lit.add(c); });
    return lit;
  };
  const sceneBatches = (n: number): Set<THREE.Object3D>[] => {
    const lit = lightHolders(), weight = new Map<THREE.Object3D, number>();
    let total = 0;
    for (const c of scene.children) {
      if (lit.has(c)) continue;
      let w = 0;
      c.traverse((o) => { const m = o as THREE.Mesh; if (m.isMesh || (o as THREE.Points).isPoints || (o as THREE.Line).isLine || (o as THREE.Sprite).isSprite) w++; });
      if (w) { weight.set(c, w); total += w; }
    }
    const per = Math.max(1, Math.ceil(total / n));
    const out: Set<THREE.Object3D>[] = [];
    let cur = new Set<THREE.Object3D>(lit), acc = 0;
    for (const [c, w] of weight) {
      cur.add(c); acc += w;
      if (acc >= per) { out.push(cur); cur = new Set(lit); acc = 0; }
    }
    if (acc > 0 || !out.length) out.push(cur);
    return out;
  };
  /** Hide every top-level child outside `inc` (all of them stay when null); returns what to put back. */
  const isolate = (inc: Set<THREE.Object3D> | null): (() => void) => {
    const hidden = inc ? scene.children.filter((c) => !inc.has(c) && c.visible) : [];
    for (const c of hidden) c.visible = false;
    return () => { for (const c of hidden) c.visible = true; };
  };
  /** Visit the scene's contents that belong to the group `inc` (everything when null). */
  const eachIn = (inc: Set<THREE.Object3D> | null, fn: (o: THREE.Object3D) => void) => {
    fn(scene);
    for (const c of scene.children) if (!inc || inc.has(c)) c.traverse(fn);
  };
  const compileGroup = async (inc: Set<THREE.Object3D> | null): Promise<void> => {
    const shown: THREE.Object3D[] = [];
    const culled: THREE.Object3D[] = [];
    const unhide = isolate(inc);
    eachIn(inc, (o) => {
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
      unhide();
    }
    try { await job; } catch (e) { console.warn('warm', e); }
    renderer.setRenderTarget(rt); // compileAsync leaves the last item's target bound
  };
  /** Compile the whole scene a slice at a time, yielding to the browser between slices. */
  const compileScene = async (): Promise<void> => {
    pipes.recent.push(`${Math.round(performance.now())} warm start`);
    for (const inc of sceneBatches(WARM_SLICES)) { await compileGroup(inc); await yieldMain(); }
    pipes.recent.push(`${Math.round(performance.now())} warm end`);
  };
  const warm = (then?: () => void): Promise<void> => (warmChain = warmChain.then(compileScene).then(() => then?.()));
  const prewarmRender = (casters: THREE.Object3D[] | null, inc: Set<THREE.Object3D> | null = null) => {
    const shown: { o: THREE.Object3D; s: THREE.Vector3 }[] = [];
    const culled: THREE.Object3D[] = [];
    const unhide = isolate(inc);
    eachIn(inc, (o) => {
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
    unhide();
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
    // each stage frame draws only the slice of the scene holding its casters (plus the lights)
    const lights = lightHolders();
    const topOf = (o: THREE.Object3D) => { while (o.parent && o.parent !== scene) o = o.parent; return o; };
    for (let i = 0; i < list.length; i += perFrame) {
      const part = list.slice(i, i + perFrame);
      const inc = new Set<THREE.Object3D>();
      for (const c of lights) inc.add(c);
      for (const o of part) inc.add(topOf(o));
      queueWarm(1, part, inc);
    }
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
      queueFullWarm();
      entering = 'warmframe';
      void loading.step(0.85, 'Almost there');
    });
    setTimeout(() => void warm(() => queueFullWarm()), 2500);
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
    // Beating a boss moves the run to the next level: its whole world is new, and drawing it before its shaders are
    // built froze the game for many seconds (it looked like a crash after the win). Cover it like the first entry:
    // the loading veil, a background compile, then the warm-up frames.
    game.onLevel = (name) => {
      if (entering) return;
      entering = 'compiling';
      void loading.show(`Entering ${name}`).then(() => {
        void Promise.race([warm(), new Promise((r) => setTimeout(r, 6000))]).then(() => {
          queueShadowStages();
          queueFullWarm();
          entering = 'warmframe';
          void loading.step(0.85, 'Almost there');
        });
      });
    };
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
    if (title.name) void cloud.useName(title.name); // cloud save (p3-save)
    localStorage.setItem('player', JSON.stringify({ name: me.name, el: me.el }));
    net.updateMe({ name: me.name, el: me.el, color: me.color });
    title.close(); title = null;
    ui.append(partyHud); drawPartyHud(partyHud, net);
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
  // Talents: the tree screen (src/ui/talents.ts). `then` runs after it closes (the pause menu comes back).
  let talentScreen: TalentScreen | null = null;
  const openTalents = (then?: () => void) => {
    if (talentScreen) return;
    talentScreen = new TalentScreen(ui, me.el as El, () => { talentScreen = null; then?.(); });
  };
  title.onContinue = () => { continueRun(); };
  title.onTalents = () => openTalents();
  /** For the UI thread and tests: the title screen's Continue button calls continueRun(). */
  (window as unknown as Record<string, unknown>).shardborn = { profile, talents, continueRun, savedRun: () => profile.savedRun(), openTalents: () => openTalents() };
  Object.assign((window as unknown as { shardborn: object }).shardborn, { cloud, backup }); // cloud save (p3-save)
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
      // one hero per slice (each clones the skeleton and builds its materials): the menu stays responsive
      for (const el of ELEMENTS) { const h = await createHero(el); if (h) spare.add(h.root); await yieldMain(); }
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
    queueFullWarm();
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
    // already captured: asking again re-locks the mouse in Chrome (a lock change, movement dropped for a moment)
    if (document.pointerLockElement === canvas) return;
    const req = canvas.requestPointerLock as unknown as (o?: { unadjustedMovement?: boolean }) => Promise<void> | undefined;
    let p: Promise<void> | undefined;
    try { p = req.call(canvas, { unadjustedMovement: true }); } catch { p = undefined; }
    p?.catch?.(() => { (canvas.requestPointerLock() as unknown as Promise<void> | undefined)?.catch?.(() => {}); });
  };
  canvas.addEventListener('click', () => { if (!title && !pause.isConnected) lock(); });

  // Pause menu: Esc releases the mouse and opens this; Resume captures it again.
  const victory = new VictoryScreen(ui, { again: () => { victory.hide(); game?.restart(); lock(); }, lobby: () => location.reload() });
  // Hold F1 (rebindable): hero info slides up from the bottom while you keep playing.
  new HeroInfo(ui, () => (game && !title && !pause.isConnected ? { el: game.combat.el, perks: game.perkSummary(), res: game.combat.kit.resource?.() ?? null } : null));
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
    devHero.style.display = settings.dev ? '' : 'none';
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
  // One rule for leaving: hero choice and new runs happen in the lobby. Leaving keeps a solo run saved at the
  // last island cleared (the lobby then offers Continue); in co-op your friends keep playing and you can rejoin.
  const toLobby = item('Leave to lobby', () => {
    const solo = net.peers.size === 0;
    const saved = solo && !!profile.savedRun();
    const text = !solo ? 'Your friends keep playing. You can pick a hero and join them again from the lobby.'
      : saved ? 'Your run is saved at the last island you cleared. Continue it from the lobby.'
      : 'This run has no save yet (runs save after the first island). It will be lost.';
    void confirmBox(ui, 'Leave to lobby?', text, 'Leave').then((ok) => { if (ok) location.reload(); });
  });
  // Developer mode only: change hero on the spot (same run, same place, upgrades carried over).
  const devHero = item('Change hero', () => {
    if (!game) return;
    const g = game;
    pauseCard.style.display = 'none'; pauseSide.style.display = 'none';
    const back = () => { pauseCard.style.display = ''; pauseSide.style.display = ''; };
    const friends = [...net.peers.values()].filter((p) => p.hello).map((p) => ({ name: p.hello!.name, el: p.hello!.el }));
    openHeroPick(ui, {
      current: g.combat.el, friends, block: g.switchBlock(),
      close: back,
      pick: (el) => {
        const why = g.switchHero(el);
        back();
        if (why) { toast(why); return; }
        me.el = el; me.color = INFO[el].color;
        localStorage.setItem('player', JSON.stringify({ name: me.name, el }));
        warmedKits.add(el);
        void warm(() => queueFullWarm());
        pause.remove(); lock();
      },
    });
  }, 'dev');
  // Restart: the host sends everyone back to the start of the level with fresh heroes.
  const restart = item('Restart run', () => {
    if (!game?.isHost()) { toast('Only the host can restart the run'); return; }
    void confirmBox(ui, 'Restart the run?', net.peers.size ? 'Everyone goes back to the start with fresh heroes. Shards and talents stay.' : 'You go back to the start with a fresh hero. Shards and talents stay.', 'Restart').then((ok) => {
      if (!ok || !game) return;
      game.restart(); pause.remove(); lock(); toast('Run restarted');
    });
  });
  (pauseCard.querySelector('.pm-items') as HTMLElement).append(resume, openSet, openTal, devHero, restart, invite, toLobby);
  pause.append(pauseCard, pauseSide);
  document.addEventListener('pointerlockchange', () => {
    if (document.pointerLockElement === canvas) pause.remove();
    else if (game && !title && !testMode && !victory.shown) openPause();
  });
  addEventListener('keydown', (e) => { if (e.code === 'KeyR' && game?.run.phase === 'victory' && net.isHost()) { victory.hide(); game.restart(); lock(); } });

  // Performance log
  const perfCtx = {
    backend,
    gpu: gpu.name,
    peers: () => net.peers.size,
    pingMs: () => net.avgPing(),
    drawCalls: () => renderer.info.render.drawCalls,
    triangles: () => renderer.info.render.triangles,
    renderScale: () => renderScale,
    pipelines: () => ({ sync: pipes.sync, async: pipes.async }),
    traffic: () => net.trafficSummary(),
    refreshHz: () => 1000 / dynRes.refreshMs,
    startup,
  };
  const perf = new Perf(perfCtx, ui);
  perfRef = perf;
  perf.showCorner(settings.showFps);
  // a strong PC with a low frame rate is almost always the browser on the wrong graphics (or none): say so
  const warnHtml = gpuWarning(gpu.name, isWebGPU);
  if (warnHtml && !testMode && sessionStorage.getItem('gpuWarned') !== gpu.name) { sessionStorage.setItem('gpuWarned', gpu.name); showWarning(warnHtml, ui); }
  perf.extra = () => ({ preset: settings.quality === 'auto' ? `auto (${tier()})` : tier(), sky: skyBake.enabled ? 'baked' : 'live' });
  if (new URL(location.href).searchParams.has('perf')) perf.toggle(true);

  // Main loop
  const timer = new THREE.Timer();
  let sendAcc = 0;
  const dynRes = new DynRes();
  let tierUpAt = -1e9, noTierUp = false;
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
      // victory screen: shows once the run is won, goes away when the host restarts
      const vv = game.run.phase === 'victory' ? game.victoryView() : null;
      if (vv && !victory.shown) victory.show(vv); else if (!vv && victory.shown) victory.hide();
      sendAcc += dt;
      if (sendAcc >= 1 / 20) { sendAcc = 0; net.broadcast(game.player.state()); }
    } else {
      title?.update(dt);
      world.update(dt, idle);
    }
    try { audio.frame(dt, camera, game); } catch (err) { console.warn('audio', err); }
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
    skyBake.update(); // lower presets: the sky is baked once into a texture (and rebaked after a level change)
    if (renderer.getRenderTarget() !== null) renderer.setRenderTarget(null); // a background compile may leave one bound
    const warmFrame = warmFrames.length > 0 && --warmFrames[0].wait <= 0;
    if (warmFrame) {
      const wf = warmFrames.shift()!;
      prewarmRender(wf.casters, wf.inc);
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
      const P = PRESETS[tier()];
      const max = P.scaleMax(), min = Math.min(max, P.scaleMin);
      const next = dynRes.frame(rawDt * 1000, t2 - t0, rawDt, renderScale, min, max);
      if (next !== null && Math.abs(next - renderScale) > 0.001) { renderScale = next; resize(); }
      // Still too slow at this preset's lowest resolution: a lighter preset. A long easy stretch: try one up
      // (never above High, and not again this session once a step up had to be undone).
      if (dynRes.tierStep !== 0) {
        const i = TIERS.indexOf(tier()), step = dynRes.tierStep;
        dynRes.tierStep = 0;
        if (step < 0 && i > 0) {
          if (now - tierUpAt < 30000) noTierUp = true;
          settings.autoTier = TIERS[i - 1]; changed();
          renderScale = PRESETS[TIERS[i - 1]].scaleMax(); resize();
          toast(`Graphics: ${TIERS[i - 1]} preset for a smoother frame rate (Settings > Graphics)`);
        } else if (step > 0 && i < TIERS.indexOf('high') && !noTierUp) {
          tierUpAt = now;
          settings.autoTier = TIERS[i + 1]; changed();
        }
      }
    }
  });

  // registries are exposed so automated tests can add sample combos / transformers at runtime
  (window as unknown as Record<string, unknown>).dbg = { renderer, scene, camera, net, perf, pipes, startup, pipeline, world, settings, changed, skyBake, setScale: (s: number) => { renderScale = s; resize(); }, game: () => game, pause: openPause, combos: COMBOS, transformers: TRANSFORMERS };
}

function esc(s: string): string {
  return s.replace(/[&<>"']/g, (c) => `&#${c.charCodeAt(0)};`);
}

main().catch((err) => {
  loading.fail();
  console.error(err);
  ui.innerHTML = `<div class="start"><div class="card panel"><h1>Could not start</h1><p>${esc(String(err?.message ?? err))}</p><p class="muted">Use a recent Chrome or Edge. Build ${BUILD}</p></div></div>`;
});
