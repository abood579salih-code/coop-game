// Browser test of the cloud save + backup. Needs: npm run build; npx vite preview --port 4185; node tests/save/mock-firestore.mjs (port 9199).
// Run: mkdir -p /tmp/shardborn-save-test && node tests/save/browser.mjs
import { chromium } from '/opt/node-tools/node_modules/playwright/index.mjs';
import fs from 'node:fs';
const URL_ = 'http://localhost:4185/';
const MOCK = 'http://localhost:9199';
let fails = 0;
const ok = (c, m) => { console.log(c ? 'ok  ' : 'FAIL', m); if (!c) fails++; };
const sleep0 = (ms) => new Promise((r) => setTimeout(r, ms));
const sleep = async (ms) => { const t = Date.now(); while (Date.now() - t < ms) { await poke(); await sleep0(Math.min(250, ms)); } };
const mock = async (p) => (await fetch(MOCK + p)).json();
const launch = () => chromium.launch({ executablePath: '/usr/bin/google-chrome', args: ['--use-angle=swiftshader', '--enable-unsafe-swiftshader', ...(process.env.NOPROXY ? ['--proxy-server=direct://', '--proxy-bypass-list=*'] : [])] });

async function open(opts = {}) {
  const br = await launch();
  const ctx0 = await br.newContext({ acceptDownloads: true });
  const ctx = { close: () => br.close(), addInitScript: (...a) => ctx0.addInitScript(...a), newPage: () => ctx0.newPage() };
  if (opts.debug) await ctx.addInitScript((m) => { localStorage.setItem('shardborn.cloudBase', m); }, MOCK + '/v1');
  const page = await ctx.newPage();
  pages.add(page); page.on('close', () => pages.delete(page));
  const errors = [], net = [];
  page.on('pageerror', (e) => errors.push(String(e)));
  page.on('console', (m) => { if (m.type() === 'error' && !/WebSocket connection|Failed to load resource/.test(m.text())) errors.push('console: ' + m.text()); });
  page.on('request', (r) => { if (/googleapis|9199|firestore/.test(r.url())) net.push(r.method() + ' ' + r.url()); });
  await page.goto(URL_);
  await page.waitForSelector('.pc-name input', { timeout: 60000 });
  await sleep(1500);
  return { ctx, page, errors, net };
}
const setName = async (page, name) => { const i = page.locator('.pc-name input'); await i.fill(name); await i.evaluate((el) => el.dispatchEvent(new Event('change', { bubbles: true }))); };
const status = (page) => page.evaluate(() => window.shardborn.cloud.status);
const waitStatus = async (page, s, ms = 15000) => { const t = Date.now(); while (Date.now() - t < ms) { if (await status(page) === s) return true; await sleep(200); } return false; };
const prof = (page) => page.evaluate(() => window.shardborn.profile.dump());
// NOTE: in this sandbox (software GPU, ~3 fps) Chrome can starve page timers while no CDP call arrives; polling pokes every open page.
const pages = new Set();
const poke = () => Promise.all([...pages].map((p) => p.evaluate(() => 0).catch(() => {})));
const until = async (fn, ms = 15000) => { const t = Date.now(); while (Date.now() - t < ms) { try { if (await fn()) return true; } catch {} await poke(); await sleep(250); } return false; };
const docOf = async (id) => { const l = await mock('/_log'); const d = l.docs[id]; return d ? JSON.parse(d.fields.data.stringValue) : null; };

// A. empty config: zero network, no errors, badge hidden
if (!process.env.SKIPA) {
  const { ctx, page, errors, net } = await open();
  await setName(page, 'Nobody');
  await page.evaluate(() => window.shardborn.profile.addShards(5));
  await sleep(4500);
  ok(net.length === 0, 'empty config: no requests to googleapis/mock (' + net.length + ')');
  ok(await status(page) === 'off', 'empty config: status off');
  ok(await page.locator('.cloud-badge').evaluate((b) => getComputedStyle(b).display) === 'none', 'empty config: badge hidden');
  ok(errors.length === 0, 'empty config: 0 page errors ' + errors.join(' | '));
  await ctx.close();
}

await mock('/_reset');
// B. device 1: name -> create doc; change -> debounced save
let d1;
{
  d1 = await open({ debug: true });
  const { page } = d1;
  await setName(page, 'Tester');
  ok(await waitStatus(page, 'synced'), 'device1: synced after name');
  let l = await mock('/_log');
  ok(l.log[0]?.method === 'GET' && l.log[1]?.method === 'PATCH' && l.log[1].query.some(([k, v]) => k === 'currentDocument.exists' && v === 'false'), 'device1: GET then PATCH with exists=false');
  ok(l.violations.length === 0, 'request shapes match Firestore REST: ' + l.violations.join(','));
  await page.evaluate(() => { window.__t0 = performance.now(); window.__d0 = Date.now(); window.shardborn.profile.addShards(50); window.shardborn.profile.learn('combo-x'); });
  await sleep(1000);
  ok((await mock('/_log')).log.length === 2, 'device1: no upload before the 3 s debounce');
  const t0 = Date.now();
  const got = await until(async () => (await docOf('tester'))?.profile.shards === 50);
  l = await mock('/_log');
  const last = l.log[l.log.length - 1];
  ok(last.method === 'PATCH' && last.query.some(([k]) => k === 'currentDocument.updateTime') && last.body.fields.rev.integerValue === '2', 'device1: change uploaded with updateTime precondition, rev 2');
  ok((await docOf('tester'))?.profile.shards === 50, 'device1: cloud has 50 shards');
  ok(await page.locator('.cloud-badge').getAttribute('data-status') === 'synced', 'device1: badge shows synced');
}
// C. device 2 (fresh browser): type the name -> load + merge, screens refresh
{
  const d2 = await open({ debug: true });
  const { page, errors } = d2;
  ok((await prof(page)).shards === 0, 'device2: starts empty');
  await setName(page, ' tester ');
  ok(await waitStatus(page, 'synced'), 'device2: synced');
  const p = await prof(page);
  ok(p.shards === 50 && p.learned.includes('combo-x'), 'device2: loaded and merged the cloud save (50 shards, learned combo)');
  ok(await page.locator('.meta-talents').textContent().then((t) => t.includes('50')), 'device2: Talents button refreshed (onChange)');
  // D. device 2 buys a talent; meanwhile device 1 earns more -> both kept
  const tid = await page.evaluate(() => { const t = window.shardborn.talents.list('core').find((n) => !n.requires.length && n.cost <= 50); window.shardborn.profile.buy(t.id); return t.id; });
  await until(async () => (await docOf('tester')).profile.talents.includes(tid));
  await d1.page.evaluate(() => window.shardborn.profile.addShards(30)); // device 1 still thinks it has the old copy
  await until(async () => (await docOf('tester')).profile.earned === 80 && (await prof(d1.page)).talents.includes(tid));
  const c = await docOf('tester');
  const p1 = await prof(d1.page);
  ok(c.profile.talents.includes(tid) && c.profile.earned === 80, `conflict merge: cloud keeps device2's talent and device1's earnings (earned ${c.profile.earned})`);
  ok(p1.talents.includes(tid) && p1.shards === c.profile.shards, 'device1 got the talent too, shards agree: ' + p1.shards);
  const l = await mock('/_log');
  ok(l.violations.length === 0, 'still no shape violations');
  // E. outage: retries until synced
  await mock('/_fail?n=2');
  await d1.page.evaluate(() => window.shardborn.profile.addShards(1));
  ok(await waitStatus(d1.page, 'offline', 8000), 'outage: status offline');
  ok(await waitStatus(d1.page, 'synced', 20000), 'outage: retried and synced');
  ok(await until(async () => (await docOf('tester')).profile.earned === 81), 'outage: change arrived after retry');
  // run: newest wins / cleared not resurrected
  await d1.page.evaluate(() => window.shardborn.profile.saveRun({ el: 1, checkpoint: 3, picksGiven: 1, pickNo: 1, hp: 80, ult: 0, taken: [], embers: 0, stones: 0, runShards: 0, killAcc: 0, time: 30, second: false }));
  ok(await until(async () => (await docOf('tester')).run?.checkpoint === 3, 4000), 'saved run uploaded quickly (<4 s incl. GET+PATCH on a busy swiftshader page)');
  await d2.page.evaluate(() => window.shardborn.cloud.flush());
  ok((await prof(d2.page)).run?.checkpoint === 3, 'device2 got the saved run');
  await d2.page.evaluate(() => window.shardborn.profile.clearRun());
  await until(async () => (await docOf('tester')).run === null);
  await d1.page.evaluate(() => window.shardborn.cloud.flush());
  ok((await prof(d1.page)).run === null, 'cleared run is not resurrected on device1');
  ok(errors.length === 0, 'device2: 0 page errors ' + errors.join(' | '));
  ok(d1.errors.length === 0, 'device1: 0 page errors ' + d1.errors.join(' | '));
  await d2.ctx.close();
}

await d1.ctx.close();
// pagehide keepalive (a fresh device: a long-running page in this sandbox's software-GPU Chrome can stop dispatching pagehide)
{
  const d = await open({ debug: true });
  await setName(d.page, 'Tester');
  await until(async () => (await status(d.page)) === 'synced' && (await prof(d.page)).profile !== null);
  ok((await prof(d.page)).earned === 81, 'third device loaded the save (earned 81)');
  await d.page.evaluate(() => { addEventListener('pagehide', () => fetch('http://localhost:9199/_mark?pagehide')); window.shardborn.profile.addShards(7); });
  const before = (await mock('/_log')).log.length;
  await d.page.close({ runBeforeUnload: true });
  const arrived = await until(async () => (await docOf('tester')).profile.earned === 88, 10000);
  const after = (await mock('/_log')).log.slice(before);
  ok(arrived && after.some((l) => l.method === 'PATCH') && !after.some((l) => l.method === 'GET' && l.path.includes('saves')), 'pagehide: pending change sent as one keepalive PATCH (' + after.map((l) => l.method + ' ' + l.path.slice(-10)).join(', ') + ')');
  await d.ctx.close();
}
// F. corrupt cloud doc ignored, overwritten by local
{
  await fetch(MOCK + '/_put', { method: 'POST', body: JSON.stringify({ id: 'broken', doc: { name: 'x', fields: { data: { stringValue: '{garbage' }, updated: { integerValue: '1' }, rev: { integerValue: '4' }, v: { integerValue: '1' } }, createTime: new Date().toISOString() } }) });
  const d = await open({ debug: true });
  await d.page.evaluate(() => window.shardborn.profile.addShards(12));
  await setName(d.page, 'Broken');
  ok(await until(async () => (await docOf('broken'))?.profile?.shards === 12), 'corrupt doc: synced');
  ok((await prof(d.page)).shards === 12 && (await docOf('broken'))?.profile.shards === 12, 'corrupt cloud data ignored, local kept and uploaded');
  ok(d.errors.length === 0, 'corrupt doc: 0 page errors ' + d.errors.join(' | '));
  // newer schema in the cloud: not overwritten
  await fetch(MOCK + '/_put', { method: 'POST', body: JSON.stringify({ id: 'future', doc: { name: 'x', fields: { data: { stringValue: JSON.stringify({ v: 9, profile: {} }) }, updated: { integerValue: '1' }, rev: { integerValue: '4' }, v: { integerValue: '9' } } } }) });
  await setName(d.page, 'Future');
  ok(await until(async () => (await status(d.page)) === 'error'), 'newer-version cloud save: status error, not overwritten');
  ok(JSON.parse((await mock('/_log')).docs.future.fields.data.stringValue).v === 9, 'newer-version doc untouched');
  await d.ctx.close();
}
// G. backup round trip via the settings panel
{
  const a = await open();
  await a.page.evaluate(() => { window.shardborn.profile.addShards(77); window.shardborn.profile.learn('bk-combo'); });
  await a.page.locator('.icon-btn[data-tip="Settings"]').dispatchEvent("click");
  await a.page.locator('.st-tabs button:has-text("Save")').dispatchEvent("click");
  ok(await a.page.locator('.settings').textContent().then((t) => t.includes('Off (saved in this browser)')), 'Save tab shows cloud off');
  const [dl] = await Promise.all([a.page.waitForEvent('download'), a.page.locator('.settings button:has-text("Download")').dispatchEvent('click')]);
  const name = dl.suggestedFilename();
  ok(/^shardborn-save-Player-\d{4}-\d\d-\d\d\.json$/.test(name) || /^shardborn-save-[\w-]+-\d{4}-\d\d-\d\d\.json$/.test(name), 'download file name ' + name);
  const file = '/tmp/shardborn-save-test/' + name; await dl.saveAs(file);
  const json = JSON.parse(fs.readFileSync(file, 'utf8'));
  ok(json.profile.shards === 77 && json.v === 1 && json.settings && json.bindings, 'backup file has the full save');
  const b = await open();
  await b.page.evaluate(() => { window.shardborn.profile.addShards(3); });
  await b.page.locator('.icon-btn[data-tip="Settings"]').dispatchEvent("click");
  await b.page.locator('.st-tabs button:has-text("Save")').dispatchEvent("click");
  // change a setting in the backup so the confirm shows
  json.settings.fov = 99; json.settingsAt = 1; fs.writeFileSync(file, JSON.stringify(json));
  let dialog = '';
  b.page.on('dialog', (d) => { dialog = d.message(); void d.accept(); });
  const [fc] = await Promise.all([b.page.waitForEvent('filechooser'), b.page.locator('.settings button:has-text("Load file")').dispatchEvent('click')]);
  await fc.setFiles(file);
  await sleep(800);
  const p = await prof(b.page);
  ok(p.shards === 77 && p.learned.includes('bk-combo'), 'backup load merged (77 shards = higher earned base)');
  ok(dialog.includes('settings') && await b.page.evaluate(() => JSON.parse(localStorage.getItem('settings')).fov) === 99, 'confirm asked, settings replaced');
  ok(await b.page.locator('.settings').textContent().then((t) => t.includes('Backup loaded')), 'message shown in the panel');
  // bad file
  fs.writeFileSync('/tmp/shardborn-save-test/bad.json', '{"hello":1}');
  const [fc2] = await Promise.all([b.page.waitForEvent('filechooser'), b.page.locator('.settings button:has-text("Load file")').dispatchEvent('click')]);
  await fc2.setFiles('/tmp/shardborn-save-test/bad.json');
  await sleep(3000);
  ok(await until(() => b.page.locator('.settings').textContent().then((t) => t.includes('not a SHARDBORN backup')), 15000) && await b.page.locator('.settings').textContent().then((t) => t.includes('not a SHARDBORN backup')) && (await prof(b.page)).shards === 77, 'invalid file rejected, nothing changed');
  ok(a.errors.length === 0 && b.errors.length === 0, 'backup: 0 page errors ' + [...a.errors, ...b.errors].join(' | '));
  ok(a.net.length === 0 && b.net.length === 0, 'backup with cloud off: no network');
  await a.ctx.close(); await b.ctx.close();
}
console.log(fails ? `${fails} FAILED` : 'ALL PASSED');
process.exit(fails ? 1 : 0);
