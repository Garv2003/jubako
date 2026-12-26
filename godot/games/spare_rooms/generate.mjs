// Makes deals.txt: deals of Spare Rooms that can be won, each with a way to do it.
//
// This is a tool, not a part of the game: the game only reads deals.txt. Run it
// only to make new deals, with plain Node 18 or newer (nothing to install), from
// godot/:
//   node games/spare_rooms/generate.mjs [seconds]
// Afterwards run the checks of `spare_rooms`, which replay the wins.
//
// Deals are shuffled fairly; a search has to win one before it is kept. The
// first use small packs. The rest are sorted by how often a hasty player wins.
// A line is: ranks, columns, cards (a letter each, row by row), and the way.
// The way ends when the rest plays itself. A move is three letters:
//   from   column 0 to 7, or a room A to D
//   count  cards moved, in base 16
//   to     column 0 to 7, R a free room, H home
import { Worker, isMainThread, parentPort, workerData } from 'node:worker_threads';
import fs from 'node:fs';
import { fileURLToPath } from 'node:url';

const rngOf = (a) => () => { a |= 0; a = (a + 0x6d2b79f5) | 0; let t = Math.imul(a ^ (a >>> 15), 1 | a); t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t; return ((t ^ (t >>> 14)) >>> 0) / 4294967296; };
const suit = (c) => Math.floor(c / 13), rank = (c) => c % 13, red = (c) => suit(c) & 1;
const SMALL = [[5, 4], [6, 5], [7, 5], [8, 6], [9, 6], [10, 7], [11, 7], [12, 8]];

function deal(r, ranks, columns) {
  const deck = [];
  for (let c = 0; c < 52; c++) if (rank(c) < ranks) deck.push(c);
  for (let i = deck.length - 1; i > 0; i--) { const j = Math.floor(r() * (i + 1)); [deck[i], deck[j]] = [deck[j], deck[i]]; }
  const cols = Array.from({ length: columns }, () => []);
  deck.forEach((c, i) => cols[i % columns].push(c));
  return { deck, ranks, columns, s: { cols, rooms: [-1, -1, -1, -1], homes: [0, 0, 0, 0] } };
}

// Cards that lie on a smaller one and so have to move once more at least.
function blocked(col) { let low = 99, n = 0; for (const c of col) { const k = rank(c); if (k > low) n++; else low = k; } return n; }
const settled = (s) => s.cols.every((c) => blocked(c) === 0);
const homely = (s, c) => s.homes[suit(c)] === rank(c);
function safe(s, c) { const k = rank(c); if (k <= 1) return true; const a = red(c) ? 0 : 1; return s.homes[a] >= k && s.homes[a + 2] >= k; }
function run(col) { let n = Math.min(1, col.length); while (n < col.length && rank(col[col.length - n - 1]) === rank(col[col.length - n]) + 1 && red(col[col.length - n - 1]) !== red(col[col.length - n])) n++; return n; }

function options(s) {
  const out = [], free = s.rooms.filter((c) => c < 0).length, blank = s.cols.filter((c) => !c.length).length;
  const sources = [];
  s.cols.forEach((col, i) => { if (col.length) sources.push([i, col[col.length - 1], run(col)]); });
  s.rooms.forEach((c, i) => { if (c >= 0) sources.push([10 + i, c, 1]); });
  for (const [from, top] of sources) if (homely(s, top)) { if (safe(s, top)) return [[from, 1, 'H']]; out.push([from, 1, 'H']); }
  for (const [from, top, len] of sources) {
    let used = false;
    s.cols.forEach((col, to) => {
      if (to === from) return;
      if (col.length) {
        const aim = col[col.length - 1], n = rank(aim) - rank(top);
        if (n < 1 || n > len || (red(aim) === red(top)) !== (n % 2 === 0) || n > (free + 1) << blank) return;
        out.push([from, n, to]);
      } else if (!used) {
        used = true;
        for (let n = 1; n <= Math.min(len, (free + 1) << (blank - 1)); n++) if (from > 9 || n < s.cols[from].length) out.push([from, n, to]);
      }
    });
    if (free && from < 10) out.push([from, 1, 'R']);
  }
  return out;
}
function play(s, [from, n, to]) {
  const t = { cols: s.cols.slice(), rooms: s.rooms.slice(), homes: s.homes.slice() };
  let cards;
  if (from > 9) { cards = [t.rooms[from - 10]]; t.rooms[from - 10] = -1; } else { const c = t.cols[from]; cards = c.slice(c.length - n); t.cols[from] = c.slice(0, c.length - n); }
  if (to === 'H') t.homes[suit(cards[0])]++;
  else if (to === 'R') t.rooms[t.rooms.indexOf(-1)] = cards[0];
  else t.cols[to] = t.cols[to].concat(cards);
  return t;
}
const keyOf = (s) => s.cols.map((c) => c.join()).sort().join('|') + '/' + s.rooms.slice().sort().join();
function guess(s) {
  let h = 0;
  for (const c of s.cols) { h += blocked(c) * 2; if (!c.length) h -= 1.5; }
  for (const c of s.rooms) if (c >= 0) h += 1.2;
  for (let i = 0; i < 4; i++) { h -= s.homes[i] * 0.7; const c = i * 13 + s.homes[i]; for (const col of s.cols) { const at = col.indexOf(c); if (at >= 0) h += (col.length - 1 - at) * 0.8; } }
  return h;
}
class Heap { constructor() { this.a = []; } push(k, v) { const a = this.a; let i = a.length; a.push([k, v]); while (i) { const p = (i - 1) >> 1; if (a[p][0] <= a[i][0]) break; [a[p], a[i]] = [a[i], a[p]]; i = p; } }
  pop() { const a = this.a, top = a[0], last = a.pop(); if (a.length) { a[0] = last; let i = 0; for (;;) { let m = i, l = 2 * i + 1; if (l < a.length && a[l][0] < a[m][0]) m = l; if (l + 1 < a.length && a[l + 1][0] < a[m][0]) m = l + 1; if (m === i) break; [a[m], a[i]] = [a[i], a[m]]; i = m; } } return top[1]; } }
function solve(start, weight, limit, most = 999) {
  const heap = new Heap(), seen = new Map();
  heap.push(0, { s: start, g: 0, up: null, m: null }); seen.set(keyOf(start), 0);
  for (let n = 0; heap.a.length && n < limit; n++) {
    const at = heap.pop();
    if (settled(at.s)) { const way = []; for (let x = at; x.up; x = x.up) way.push(x.m); return { way: way.reverse(), n }; }
    if (at.g >= most) continue;
    for (const m of options(at.s)) {
      const s = play(at.s, m), key = keyOf(s), old = seen.get(key);
      if (old !== undefined && old <= at.g + 1) continue;
      seen.set(key, at.g + 1);
      heap.push((at.g + 1) * weight + guess(s), { s, g: at.g + 1, up: at, m });
    }
  }
  return null;
}
// Looks one move ahead and never takes a move back.
function hasty(s, r) {
  const seen = new Set();
  for (let i = 0; i < 160; i++) {
    if (settled(s)) return 1;
    seen.add(keyOf(s));
    let best = null, low = 1e9;
    for (const m of options(s)) { const t = play(s, m); if (seen.has(keyOf(t))) continue; const v = guess(t) + r() * 2.5; if (v < low) { low = v; best = t; } }
    if (!best) return 0;
    s = best;
  }
  return 0;
}

if (!isMainThread) {
  const { seed, seconds } = workerData, r = rngOf(seed), until = Date.now() + seconds * 1000, found = [], small = [];
  let tried = 0, work = [];
  const make = (ranks, columns) => {
    const d = deal(r, ranks, columns);
    let best = null;
    const quick = solve(d.s, 0.2, 12000);
    if (!quick) return null;
    best = quick.way;
    for (const w of [0.5, 0.9]) { const p = solve(d.s, w, 2500, best.length); if (p && p.way.length < best.length) best = p.way; }
    let wins = 0;
    for (let i = 0; i < 40; i++) wins += hasty(d.s, r);
    return { ...d, s: null, way: best, n: quick.n, ease: wins / 40 };
  };
  for (const [ranks, columns] of SMALL) for (let i = 0; i < 6; i++) { const d = make(ranks, columns); if (d) small.push(d); }
  while (Date.now() < until) { tried++; const d = make(13, 8); if (d) found.push(d); }
  parentPort.postMessage({ found, tried, small });
} else {
  const seconds = +(process.argv[2] || 80), found = [], small = []; let tried = 0;
  await Promise.all([1, 2, 3].map((seed) => new Promise((ok, no) => {
    const w = new Worker(fileURLToPath(import.meta.url), { workerData: { seed, seconds } });
    w.on('message', (m) => { found.push(...m.found); small.push(...m.small); tried += m.tried; });
    w.on('error', no); w.on('exit', ok);
  })));
  console.log('won', found.length, 'of', tried);
  const deals = SMALL.map(([ranks], i) => small.filter((d) => d.ranks === ranks && d.way.length > 4).sort((a, b) => a.way.length - b.way.length)[Math.min(2 + i, 8)]);
  found.sort((a, b) => b.ease - a.ease || a.n - b.n);
  const count = Math.min(232, found.length);
  for (let i = 0; i < count; i++) deals.push(found[Math.floor(i * found.length / count)]);
  console.log('ease', deals.map((d) => d.ease.toFixed(2)).join(' '));
  console.log('moves', deals.map((d) => d.way.length).join(' '));
  const ns = found.map((d) => d.n).sort((a, b) => a - b);
  console.log('search', ns[ns.length >> 1], ns[Math.floor(ns.length * 0.9)], ns[ns.length - 1]);
  const code = (c) => String.fromCharCode(c < 26 ? 65 + c : 71 + c);
  const text = deals.map((d) => [d.ranks, d.columns, d.deck.map(code).join(''), d.way.map(([f, n, t]) => (f > 9 ? 'ABCD'[f - 10] : f) + n.toString(16) + t).join('')].join(' ')).join('\n');
  fs.writeFileSync(fileURLToPath(new URL('deals.txt', import.meta.url)), text + '\n');
}
