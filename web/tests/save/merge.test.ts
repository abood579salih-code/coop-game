// Merge rules unit test. Run: npx rolldown tests/save/merge.test.ts --format esm --file /tmp/merge.test.mjs && node /tmp/merge.test.mjs
import { merge, mergeProfile, parsePayload, canon, nameKey, emptyProfile, SAVE_VERSION, type Payload } from '../../src/savedata';
let fails = 0, n = 0;
const ok = (c: boolean, m: string) => { n++; if (!c) { fails++; console.log('FAIL', m); } else console.log('ok  ', m); };
const cost = (id: string) => ({ a: 10, b: 20, c: 30 } as Record<string, number>)[id] ?? 0;
const P = (o: Partial<Payload> & { prof?: Partial<ReturnType<typeof emptyProfile>> } = {}): Payload => ({
  v: 1, name: 'bob', savedAt: 0, run: null, settings: null, settingsAt: 0, bindings: null, bindingsAt: 0, ...o,
  profile: { ...emptyProfile(), ...(o.prof ?? {}) },
});
const run = (savedAt: number, cp = 2) => ({ v: SAVE_VERSION, el: 0, checkpoint: cp, picksGiven: 1, pickNo: 1, hp: 50, ult: 0, taken: ['x'], embers: 0, stones: 0, runShards: 0, killAcc: 0, time: 10, second: false, savedAt });

// older local vs newer cloud: cloud progress kept, nothing reverts
{
  const local = P({ prof: { shards: 50, earned: 50, talents: [], learned: ['c1'] } });
  const cloud = P({ prof: { shards: 70, earned: 100, talents: ['a'], learned: ['c1', 'c2'] }, settings: { fov: 90 }, settingsAt: 200 });
  const m = merge(local, cloud, cost);
  ok(m.profile.shards === 70 && m.profile.earned === 100, 'older local vs newer cloud: cloud shards/earned win');
  ok(m.profile.talents.join() === 'a', 'older local: cloud talents kept');
  ok(m.settings?.fov === 90, 'newer cloud settings win over never-changed local');
  const m2 = merge(cloud, local, cost);
  ok(canon(m) === canon(m2), 'merge order does not matter (old/new)');
}
// talents union with divergent spending
{
  const a = P({ prof: { shards: 100, earned: 100, talents: ['a'] } }); // played more, bought a earlier
  const b = P({ prof: { shards: 10, earned: 60, talents: ['a', 'b'] } }); // bought b offline (cost 20)
  const m = merge(a, b, cost);
  ok(m.profile.talents.sort().join() === 'a,b', 'talents union');
  ok(m.profile.shards === 80, 'talent only in other save is paid from base shards (100-20=80), got ' + m.profile.shards);
  ok(m.profile.earned === 100, 'earned = max');
}
// earned never decreases; shards never negative
{
  const a = P({ prof: { shards: 5, earned: 500, talents: [] } });
  const b = P({ prof: { shards: 0, earned: 10, talents: ['c'] } });
  const m = merge(a, b, cost);
  ok(m.profile.earned === 500 && m.profile.shards === 0, 'earned never decreases, shards clamp at 0');
  const x = merge(m, P(), cost);
  ok(x.profile.earned === 500 && x.profile.talents.includes('c'), 'merging with an empty save loses nothing');
}
// learned union, stats merge
{
  const a = P({ prof: { learned: ['x', 'y'], stats: { 0: { runs: 5, wins: 1, bestTime: 300, bestIsland: 4 } } } });
  const b = P({ prof: { learned: ['y', 'z'], stats: { 0: { runs: 3, wins: 2, bestTime: 250, bestIsland: 3 }, 2: { runs: 1, wins: 0, bestTime: 0, bestIsland: 1 } } } });
  const m = merge(a, b, cost);
  ok(m.profile.learned.sort().join() === 'x,y,z', 'learned combos union');
  const s = m.profile.stats[0];
  ok(s.runs === 5 && s.wins === 2 && s.bestTime === 250 && s.bestIsland === 4, 'stats max / fastest time');
  ok(m.profile.stats[2]?.runs === 1, 'stats from only one side kept');
  const c = merge(P({ prof: { stats: { 1: { runs: 1, wins: 0, bestTime: 0, bestIsland: 0 } } } }), P({ prof: { stats: { 1: { runs: 1, wins: 1, bestTime: 99, bestIsland: 0 } } } }), cost);
  ok(c.profile.stats[1].bestTime === 99, 'bestTime 0 means none');
}
// run: newest wins, cleared tombstone
{
  const a = P({ run: run(1000, 2) }), b = P({ run: run(2000, 5) });
  ok(merge(a, b, cost).run?.checkpoint === 5 && merge(b, a, cost).run?.checkpoint === 5, 'saved run: newest timestamp wins');
  ok(merge(P(), b, cost).run?.checkpoint === 5, 'run kept when only one side has it');
  const cleared = P({ prof: { runCleared: 3000 } });
  ok(merge(cleared, b, cost).run === null, 'run finished after the cloud copy was saved: not resurrected');
  const newer = P({ run: run(4000, 3) });
  ok(merge(cleared, newer, cost).run?.checkpoint === 3, 'run saved after the clear survives');
}
// corrupt data ignored
{
  ok(parsePayload('{not json') === null, 'corrupt JSON -> null');
  ok(parsePayload('{"v":1}') === null, 'missing profile -> null');
  ok(parsePayload(JSON.stringify({ v: 99, profile: {} })) === 'newer', 'newer schema -> newer');
  const p = parsePayload(JSON.stringify({ v: 1, profile: { shards: 'lots', earned: -5, talents: ['a', 5, null], learned: 'x', stats: { 0: 'bad', 1: { runs: 2 } } }, run: { v: 1, el: 9, checkpoint: 2 }, settings: { fov: 80, evil: { a: 1 } }, bindings: { jump: 'Space', x: 4 } }));
  ok(!!p && p !== 'newer' && p.profile.shards === 0 && p.profile.earned === 0 && p.profile.talents.join() === 'a' && p.profile.learned.length === 0, 'bad fields dropped one by one');
  ok(!!p && p !== 'newer' && p.run === null && p.profile.stats[1].runs === 2 && !p.profile.stats[0], 'bad run / stats dropped');
  ok(!!p && p !== 'newer' && p.settings?.fov === 80 && !('evil' in (p.settings ?? {})) && p.bindings?.jump === 'Space' && !('x' in (p.bindings ?? {})), 'settings / bindings filtered');
}
// settings: newest wins
{
  const a = P({ settings: { fov: 70 }, settingsAt: 500, bindings: { jump: 'KeyJ' }, bindingsAt: 100 });
  const b = P({ settings: { fov: 90 }, settingsAt: 400, bindings: { jump: 'Space' }, bindingsAt: 900 });
  const m = merge(a, b, cost);
  ok(m.settings?.fov === 70 && m.bindings?.jump === 'Space', 'settings and bindings: each newest wins');
}
// idempotent
{
  const a = P({ prof: { shards: 40, earned: 90, talents: ['a', 'b'], learned: ['q'] }, run: run(10) });
  ok(canon(merge(a, a, cost)) === canon(a), 'merge(x, x) = x');
}
ok(nameKey('  H1Bomba ') === 'h1bomba' && nameKey('Bob Smith') === 'bob_20_smith' && nameKey('a/b') === 'a_2f_b' && nameKey('') === '' && nameKey('__x__') === '_5f__5f_x_5f__5f_', 'name keys safe');
console.log(`${n - fails}/${n} passed`);
process.exit(fails ? 1 : 0);
