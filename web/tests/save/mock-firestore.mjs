// Firestore REST mock for tests/save/browser.mjs: GET/PATCH saves/{id} with strict request-shape checks, preconditions, CORS.
// Inspect: /_log, reset: /_reset, outage: /_fail?n=2, seed a doc: POST /_put {id, doc}.
// Tiny Firestore REST mock: GET/PATCH projects/*/databases/(default)/documents/saves/{id}, strict shape checks.
import http from 'node:http';
const docs = new Map(); const log = []; const violations = [];
let failNext = 0;
const ts = () => { const d = new Date(); return d.toISOString().replace(/\.(\d{3})Z$/, (_, ms) => `.${ms}${String(Math.floor(Math.random() * 1000)).padStart(3, '0')}Z`); };
const cors = { 'Access-Control-Allow-Origin': '*', 'Access-Control-Allow-Methods': 'GET,PATCH,OPTIONS', 'Access-Control-Allow-Headers': 'content-type', 'Access-Control-Max-Age': process.env.MAXAGE ?? '3600' };
const send = (res, code, body) => { res.writeHead(code, { ...cors, 'Content-Type': 'application/json' }); res.end(JSON.stringify(body)); };
const err = (res, code, status, message) => send(res, code, { error: { code, message, status } });
http.createServer((req, res) => {
  const u = new URL(req.url, 'http://x');
  if (u.pathname === '/_log') return send(res, 200, { log: log.filter((l) => l.method !== 'OPTIONS'), preflights: log.filter((l) => l.method === 'OPTIONS').length, violations, docs: Object.fromEntries(docs) });
  if (u.pathname === '/_reset') { docs.clear(); log.length = 0; violations.length = 0; return send(res, 200, {}); }
  if (u.pathname === '/_fail') { failNext = Number(u.searchParams.get('n') || 1); return send(res, 200, {}); }
  if (u.pathname === '/_put') { let b = ''; req.on('data', (c) => b += c); req.on('end', () => { const { id, doc } = JSON.parse(b); docs.set(id, { ...doc, updateTime: ts() }); send(res, 200, {}); }); return; }
  if (req.method === 'OPTIONS') { log.push({ method: 'OPTIONS', path: u.pathname, query: [] }); res.writeHead(204, cors); return res.end(); }
  let body = '';
  req.on('data', (c) => body += c);
  req.on('end', () => {
    log.push({ method: req.method, path: u.pathname, query: [...u.searchParams.entries()], body: body ? JSON.parse(body) : null, keepalive: req.headers['sec-fetch-mode'] });
    if (failNext > 0) { failNext--; return err(res, 503, 'UNAVAILABLE', 'mock outage'); }
    const m = /^\/v1\/projects\/([^/]+)\/databases\/\(default\)\/documents\/saves\/([^/]+)$/.exec(u.pathname);
    if (!m) { violations.push('bad path ' + u.pathname); return err(res, 404, 'NOT_FOUND', 'bad path'); }
    if (!u.searchParams.get('key')) violations.push('missing key');
    const id = decodeURIComponent(m[2]), name = `projects/${m[1]}/databases/(default)/documents/saves/${id}`;
    const cur = docs.get(id);
    if (req.method === 'GET') return cur ? send(res, 200, cur) : err(res, 404, 'NOT_FOUND', `No document to update: ${name}`);
    if (req.method !== 'PATCH') return err(res, 405, 'INVALID_ARGUMENT', 'method');
    const mask = u.searchParams.getAll('updateMask.fieldPaths').sort().join();
    if (mask !== 'data,rev,updated,v') violations.push('mask ' + mask);
    let doc; try { doc = JSON.parse(body); } catch { violations.push('body not json'); return err(res, 400, 'INVALID_ARGUMENT', 'json'); }
    const f = doc.fields ?? {};
    const keys = Object.keys(doc).join(), fk = Object.keys(f).sort().join();
    if (keys !== 'fields') violations.push('doc keys ' + keys);
    if (fk !== 'data,rev,updated,v') violations.push('field keys ' + fk);
    if (typeof f.data?.stringValue !== 'string' || Object.keys(f.data).length !== 1) violations.push('data not stringValue');
    for (const k of ['updated', 'rev', 'v']) if (typeof f[k]?.integerValue !== 'string' || !/^-?\d+$/.test(f[k].integerValue) || Object.keys(f[k]).length !== 1) violations.push(k + ' not integerValue string');
    if ((f.data?.stringValue ?? '').length >= 200000) return err(res, 403, 'PERMISSION_DENIED', 'Missing or insufficient permissions.');
    const ex = u.searchParams.get('currentDocument.exists'), ut = u.searchParams.get('currentDocument.updateTime');
    if (ex === 'false' && cur) return err(res, 409, 'ALREADY_EXISTS', `Document already exists: ${name}`);
    if (ut && (!cur || cur.updateTime !== ut)) return err(res, cur ? 400 : 404, cur ? 'FAILED_PRECONDITION' : 'NOT_FOUND', 'the stored version does not match the required base version');
    const now = ts();
    const out = { name, fields: f, createTime: cur?.createTime ?? now, updateTime: now };
    docs.set(id, out);
    send(res, 200, out);
  });
}).listen(9199, () => console.log('mock on 9199'));
