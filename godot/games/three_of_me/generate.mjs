// Makes rooms.txt, one room a line: the room, then the walk of every self in the
// shortest way that needs the fewest selves.
//
// A tool, not a part of the game. The search is too heavy for GDScript, so it
// runs with plain Node 18 or newer, nothing to install, from godot/:
//   node games/three_of_me/generate.mjs [seconds]
// Afterwards run the checks of three_of_me: they walk every way again with the
// rules of the game itself.
//
// # wall   . floor   S start   E way out   a b c plates   A B C gates
// A gate is open while somebody stands on every plate of its letter. All selves
// start together, and an earlier self only knows of selves before it, so its
// own walk has to work without the later ones.
//
// Finds are kept in a pool in the folder for temporary files, so more runs make
// better rooms.
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { Worker, isMainThread, parentPort, workerData } from 'node:worker_threads';
import { fileURLToPath } from 'node:url';

const SECONDS = +(process.argv[2] || 60);
const THREADS = 3;
const POOL = path.join(os.tmpdir(), 'three_of_me_pool.json');
const FILE = fileURLToPath(new URL('rooms.txt', import.meta.url));
let seed = isMainThread ? 1 : workerData;
const rnd = () => { seed |= 0; seed = (seed + 0x6d2b79f5) | 0; let t = Math.imul(seed ^ (seed >>> 15), 1 | seed); t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t; return ((t ^ (t >>> 14)) >>> 0) / 4294967296; };
const int = (a, b) => a + Math.floor(rnd() * (b - a + 1));
const pick = (list) => list[int(0, list.length - 1)];

const FIRST = [
  'a.S../####A/.E...',
  'a.S../##A##/..E..',
  '..S../a###./.#E#./.#A#./.....',
  'S.a.#/##A##/..b../#B###/...E#',
  'a.S.b/#####/..E..'.replace('#####', '##A##').replace('/..E..', '/.....').concat('/##B##/..E..'),
];

function read(text) {
  const rows = text.split('/'), w = rows[0].length, h = rows.length;
  const tiles = rows.join('');
  const cells = [], at = new Map();
  for (let i = 0; i < tiles.length; i++) if (tiles[i] !== '#') { at.set(i, cells.length); cells.push(i); }
  const n = cells.length, near = [], gate = new Int8Array(n).fill(-1), plate = new Int8Array(n).fill(-1);
  const need = [0, 0, 0];
  let start = -1, end = -1;
  cells.forEach((c, i) => {
    const x = c % w, y = (c / w) | 0, t = tiles[c];
    near.push([[-1, 0], [1, 0], [0, -1], [0, 1]].map(([dx, dy]) => x + dx < 0 || x + dx >= w || y + dy < 0 || y + dy >= h ? -1 : at.get(c + dx + dy * w) ?? -1));
    if (t === 'S') start = i; if (t === 'E') end = i;
    if ('ABC'.includes(t)) gate[i] = t.charCodeAt(0) - 65;
    if ('abc'.includes(t)) { plate[i] = t.charCodeAt(0) - 97; need[plate[i]]++; }
  });
  return { w, h, tiles, n, near, gate, plate, need, start, end };
}

// The fewest turns with k selves, or null. Layer by layer over where all stand;
// among ways of the same length the one with the fewest steps.
function solve(room, k, most = 40) {
  const { n, near, gate, plate, need, start, end } = room;
  const total = n ** k;
  const cost = new Int32Array(total).fill(-1), from = new Int32Array(total).fill(-1), depth = new Int16Array(total).fill(-1);
  let first = 0;
  for (let i = 0; i < k; i++) first = first * n + start;
  cost[first] = 0; depth[first] = 0;
  let line = [first];
  const p = new Array(k), opts = new Array(k);
  for (let t = 1; line.length && t <= most; t++) {
    const next = [];
    let best = -1;
    for (const s of line) {
      let r = s;
      for (let i = k - 1; i >= 0; i--) { p[i] = r % n; r = (r / n) | 0; }
      for (let i = 0; i < k; i++) {
        // Different plates that selves 0 to i press now.
        const open = [0, 0, 0];
        for (let j = 0; j <= i; j++) if (plate[p[j]] >= 0 && !p.slice(0, j).includes(p[j])) open[plate[p[j]]]++;
        const list = [p[i]];
        for (const to of near[p[i]]) {
          if (to < 0 || (i < k - 1 && to === end)) continue;
          if (gate[to] >= 0 && open[gate[to]] < need[gate[to]]) continue;
          list.push(to);
        }
        opts[i] = list;
      }
      const go = (i, code, steps) => {
        if (i === k) {
          const c = cost[s] + steps;
          if (depth[code] < 0) { depth[code] = t; cost[code] = c; from[code] = s; next.push(code); }
          else if (depth[code] === t && c < cost[code]) { cost[code] = c; from[code] = s; }
          if (code % n === end && depth[code] === t && (best < 0 || cost[code] < cost[best])) best = code;
          return;
        }
        for (const to of opts[i]) go(i + 1, code * n + to, steps + (to !== p[i] ? 1 : 0));
      };
      go(0, 0, 0);
    }
    if (best >= 0) {
      const states = [best];
      while (from[states[0]] >= 0) states.unshift(from[states[0]]);
      const walks = [];
      for (let i = 0; i < k; i++) {
        const div = n ** (k - 1 - i);
        const spots = states.map((c) => Math.floor(c / div) % n);
        let walk = '';
        for (let j = 1; j < spots.length; j++) walk += spots[j] === spots[j - 1] ? 'W' : 'LRUD'[near[spots[j - 1]].indexOf(spots[j])];
        walks.push([walk.replace(/W+$/, ''), spots]);
      }
      return { turns: t, walks, steps: cost[best], seen: states.length };
    }
    line = next;
  }
  return null;
}

// Whether there would be a way with any number of selves: a quick no for most.
function hopeful(room) {
  const { n, near, gate, plate, need, start, end } = room;
  const seen = new Uint8Array(n);
  for (;;) {
    const have = [0, 0, 0];
    for (let i = 0; i < n; i++) if (seen[i] && plate[i] >= 0) have[plate[i]]++;
    const line = [start], now = new Uint8Array(n); now[start] = 1;
    for (let j = 0; j < line.length; j++) for (const to of near[line[j]]) if (to >= 0 && !now[to] && (gate[to] < 0 || have[gate[to]] >= need[gate[to]])) { now[to] = 1; line.push(to); }
    if (now[end]) return true;
    if (now.every((v, i) => v === seen[i])) return false;
    seen.set(now);
  }
}

function random(plan) {
  const { w, h, gates, double } = plan;
  const tiles = new Array(w * h).fill('.');
  const walls = int(Math.floor(w * h * 0.26), Math.floor(w * h * 0.42));
  // Walls in short runs look like rooms, not like noise.
  for (let placed = 0; placed < walls;) {
    let x = int(0, w - 1), y = int(0, h - 1);
    const [dx, dy] = pick([[1, 0], [0, 1]]);
    for (let i = int(1, 4); i > 0 && x < w && y < h; i--, x += dx, y += dy) if (tiles[y * w + x] === '.') { tiles[y * w + x] = '#'; placed++; }
  }
  const free = (x, y) => x >= 0 && y >= 0 && x < w && y < h && tiles[y * w + x] !== '#';
  // Only the largest open part is kept.
  const part = new Int8Array(w * h);
  let big = [];
  for (let i = 0; i < w * h; i++) {
    if (tiles[i] === '#' || part[i]) continue;
    const found = [i]; part[i] = 1;
    for (let j = 0; j < found.length; j++) {
      const x = found[j] % w, y = (found[j] / w) | 0;
      for (const [dx, dy] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) if (free(x + dx, y + dy) && !part[(y + dy) * w + x + dx]) { part[(y + dy) * w + x + dx] = 1; found.push((y + dy) * w + x + dx); }
    }
    if (found.length > big.length) big = found;
  }
  if (big.length < w * h * 0.5) return null;
  for (let i = 0; i < w * h; i++) if (!big.includes(i)) tiles[i] = '#';
  const lanes = big.filter((i) => {
    const x = i % w, y = (i / w) | 0;
    const a = free(x - 1, y), b = free(x + 1, y), c = free(x, y - 1), d = free(x, y + 1);
    return (a && b && !c && !d) || (c && d && !a && !b);
  });
  if (lanes.length < gates) return null;
  const take = (list) => { const left = list.filter((i) => tiles[i] === '.'); if (!left.length) return -1; return pick(left); };
  for (let g = 0; g < gates; g++) {
    const i = take(lanes); if (i < 0) return null;
    tiles[i] = 'ABC'[g];
  }
  for (let g = 0; g < gates; g++) for (let j = 0; j < (g === 0 && double ? 2 : 1); j++) { const i = take(big); if (i < 0) return null; tiles[i] = 'abc'[g]; }
  const s = take(big); if (s < 0) return null; tiles[s] = 'S';
  const e = take(big); if (e < 0) return null; tiles[e] = 'E';
  const rows = [];
  for (let y = 0; y < h; y++) rows.push(tiles.slice(y * w, y * w + w).join(''));
  return rows.join('/');
}

// What a level asks of the head.
function judge(text, room, found) {
  const k = found.walks.length;
  let used = new Set(), swaps = 0, waits = 0, held = 0;
  found.walks.forEach(([walk, spots], i) => {
    let last = -1; const seen = [];
    spots.forEach((c, t) => { if (room.gate[c] >= 0) used.add(room.gate[c]); if (room.plate[c] >= 0 && t > 0 && spots[t - 1] === c) { if (room.plate[c] !== last) { seen.push(c); last = room.plate[c]; } } });
    swaps += Math.max(0, seen.length - 1);
    held += seen.length;
    waits += [...walk].filter((c) => c === 'W').length;
  });
  const plates = [...text].filter((c) => 'abc'.includes(c)).length;
  return { used: used.size, saved: plates + 1 - k, swaps, waits, score: found.turns * 0.7 + found.steps * 0.3 + swaps * 5 + held * 1.5 + used.size * 2 + (k - 2) * 4 };
}

const PLANS = [
  { w: 5, h: 5, gates: 1, par: 2, from: 6, to: 10 },
  { w: 6, h: 5, gates: 2, par: 2, from: 10, to: 26 },
  { w: 6, h: 6, gates: 2, par: 3, from: 14, to: 44 },
  { w: 6, h: 6, gates: 2, double: true, par: 3, from: 22, to: 60 },
  { w: 7, h: 6, gates: 3, par: 2, from: 24, to: 60 },
  { w: 7, h: 6, gates: 3, par: 3, from: 30, to: 80 },
  { w: 7, h: 7, gates: 3, par: 3, from: 46, to: 80 },
  { w: 7, h: 7, gates: 3, double: true, par: 3, from: 50, to: 80 },
];
const LEVELS = 80;

function search() {
  const pools = PLANS.map(() => []);
  PLANS.forEach((plan, index) => {
    const until = Date.now() + (SECONDS * 1000) / PLANS.length;
    while (Date.now() < until) {
      const text = random(plan);
      if (!text) continue;
      const room = read(text);
      if (!hopeful(room) || solve(room, 1)) continue;
      let found = solve(room, 2);
      if (found && plan.par === 3) continue;
      if (!found) { if (plan.par === 2) continue; found = solve(room, 3); }
      if (!found || found.turns < 5) continue;
      const mark = judge(text, room, found);
      // Every gate has to matter.
      if (mark.used < plan.gates) continue;
      if (plan.par === 2 && plan.gates > 1 && mark.saved < 1) continue;
      pools[index].push({ text, found, mark });
    }
  });
  return pools;
}

if (!isMainThread) {
  parentPort.postMessage(search());
} else {
  const pools = fs.existsSync(POOL) ? JSON.parse(fs.readFileSync(POOL)) : PLANS.map(() => []);
  const from = pools.flat().length;
  const made = await Promise.all(Array.from({ length: THREADS }, (_, i) => new Promise((done, fail) => {
    const worker = new Worker(fileURLToPath(import.meta.url), { workerData: from * 10 + i + 1, argv: process.argv.slice(2) });
    worker.on('message', done); worker.on('error', fail);
  })));
  for (const some of made) some.forEach((list, i) => pools[i].push(...list));
  pools.forEach((list, i) => {
    const known = new Set();
    pools[i] = list.filter((one) => !known.has(one.text) && known.add(one.text)).sort((a, b) => a.mark.score - b.mark.score);
    if (pools[i].length > 1500) pools[i] = pools[i].filter((one, j) => j % 2 || one.mark.swaps > 0);
  });
  fs.writeFileSync(POOL, JSON.stringify(pools));
  choose(pools);
}

function choose(pools) {
const out = [];
for (const text of FIRST) {
  const room = read(text);
  let found = null;
  for (let k = 1; k <= 3 && !found; k++) found = solve(room, k);
  out.push([text, found]);
}
pools.forEach((p, i) => console.error(i, p.length, p.length ? [p[0].mark.score, p[p.length - 1].mark.score].map((x) => x.toFixed(1)) : ''));

// Difficulty rises evenly; every fifth room is a rest. Kinds take turns.
const taken = new Set();
const report = [];
for (let level = FIRST.length + 1; level <= LEVELS; level++) {
  const t = (level - 6) / (LEVELS - 6);
  let wish = 11 + 37 * t ** 0.85 - (level % 5 === 0 ? 5 : 0);
  const kinds = PLANS.map((_, i) => i).filter((i) => level >= PLANS[i].from && level <= PLANS[i].to);
  let best = null;
  for (let turn = 0; turn < kinds.length; turn++) {
    const kind = kinds[(level + turn) % kinds.length];
    for (const one of pools[kind]) {
      if (taken.has(one.text)) continue;
      const off = Math.abs(one.mark.score - wish) + turn * 1.5 - one.mark.swaps * 0.8 - one.mark.saved * 0.8;
      if (!best || off < best.off) best = { ...one, off, kind };
    }
  }
  if (!best) { console.error('too few rooms: run again'); return; }
  taken.add(best.text);
  out.push([best.text, best.found]);
  report.push(`${level}:${best.kind}/${best.mark.score.toFixed(0)}(${wish.toFixed(0)}) t${best.found.turns} s${best.mark.swaps} v${best.mark.saved}`);
}
console.error(report.join('  '));
fs.writeFileSync(FILE, out.map(([text, found]) => `${text} ${found.walks.map((w) => w[0]).join(',')}`).join('\n') + '\n');
}
