// Makes boards.txt, one board a line: the rows, and a way to win as pairs of
// squares (from, to) in base 36.
//
// A tool, not a part of the game. It runs with plain Node 18 or newer, nothing
// to install, from godot/:
//   node games/take_them_all/generate.mjs [seconds] [first level] [last level]
// Boards already there stay unless a better one is found.
// Afterwards run the checks of take_them_all: they play every way again.
//
// . empty   # no square   K Q R B N pieces, a small letter for the crowned one,
// which has to be the last. Boards are made backwards from the last piece. For
// each the exact chance is worked out that somebody who takes without thinking
// wins, and that chance falls from level to level.
import fs from 'node:fs';
import { fileURLToPath } from 'node:url';

const SECONDS = +(process.argv[2] || 60);
const FILE = fileURLToPath(new URL('boards.txt', import.meta.url));
const LEVELS = 90, MOST = 4000;
const FROM = +(process.argv[3] || 1), TO = +(process.argv[4] || LEVELS);
let seed = Date.now() | 0;
const rnd = () => { seed |= 0; seed = (seed + 0x6d2b79f5) | 0; let t = Math.imul(seed ^ (seed >>> 15), 1 | seed); t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t; return ((t ^ (t >>> 14)) >>> 0) / 4294967296; };
const int = (a, b) => a + Math.floor(rnd() * (b - a + 1));
const pick = (list) => list[int(0, list.length - 1)];
const LINES = [[1, 0], [-1, 0], [0, 1], [0, -1]], SLANTS = [[1, 1], [1, -1], [-1, 1], [-1, -1]];
const HOPS = [[1, 2], [2, 1], [-1, 2], [-2, 1], [1, -2], [2, -1], [-1, -2], [-2, -1]];
const WAYS = { K: [[...LINES, ...SLANTS], 1], Q: [[...LINES, ...SLANTS], 9], R: [LINES, 9], B: [SLANTS, 9], N: [HOPS, 1] };

// Squares a piece can reach: [taken squares, empty squares].
function reach(cells, n, at) {
  const [ways, far] = WAYS[cells[at].toUpperCase()], hit = [], free = [];
  for (const [dx, dy] of ways) {
    let x = at % n, y = (at / n) | 0;
    for (let i = 0; i < far; i++) {
      x += dx; y += dy;
      if (x < 0 || y < 0 || x >= n || y >= n) break;
      const to = y * n + x;
      if (cells[to] === '#') break;
      if (cells[to] !== '.') { hit.push(to); break; }
      free.push(to);
    }
  }
  return [hit, free];
}

const small = (c) => c >= 'a' && c <= 'z';
// The chance of winning by luck, with the number of positions looked at.
function judge(cells, n) {
  const known = new Map();
  const go = (now, left) => {
    const key = now.join('');
    if (known.has(key)) return known.get(key);
    if (known.size > MOST) return 0;
    if (left === 1) { known.set(key, 1); return 1; }
    let sum = 0, count = 0;
    known.set(key, 0);
    for (let at = 0; at < now.length; at++) {
      if (now[at] === '.' || now[at] === '#') continue;
      for (const to of reach(now, n, at)[0]) {
        count++;
        if (small(now[to])) continue;
        const next = now.slice(); next[to] = next[at]; next[at] = '.';
        sum += go(next, left - 1);
      }
    }
    const p = count ? sum / count : 0;
    known.set(key, p);
    return p;
  };
  const left = cells.filter((c) => c !== '.' && c !== '#').length;
  return [go(cells, left), known.size, known];
}

function make(n, count, holes, crown) {
  const cells = new Array(n * n).fill('.');
  for (let i = 0; i < holes; i++) cells[int(0, n * n - 1)] = '#';
  const kinds = pick(['RBNK', 'RBNKQ', 'RBN', 'RBNNK', 'BBNRK', 'RRBNQ']);
  const first = int(0, n * n - 1);
  if (cells[first] === '#') return null;
  cells[first] = pick([...kinds]);
  if (crown) cells[first] = cells[first].toLowerCase();
  const way = [];
  for (let k = 1; k < count; k++) {
    const moves = [];
    cells.forEach((c, at) => { if (c !== '.' && c !== '#') for (const to of reach(cells, n, at)[1]) moves.push([at, to]); });
    if (!moves.length) return null;
    const [at, to] = pick(moves);
    cells[to] = cells[at];
    let kind = pick([...kinds]);
    if ((kind === 'Q' || kind === 'K') && cells.some((c) => c.toUpperCase() === kind)) kind = pick(['R', 'B', 'N']);
    cells[at] = kind;
    way.unshift([to, at]);
  }
  return { cells, way };
}

const plan = (level) => {
  if (level <= 5) return [[3, 2, 0, false, 1], [3, 3, 0, false, 0.5], [4, 3, 0, false, 0.4], [4, 4, 0, false, 0.4], [4, 4, 0, false, 0.3]][level - 1];
  const t = (level - 6) / (LEVELS - 6), rest = level % 5 === 0;
  const count = Math.round(4.6 + 5.4 * t ** 0.85) - (rest ? 1 : 0);
  return [level < 34 ? 4 : 5, count, level > 20 && level % 3 === 0 ? (level < 34 ? 2 : 4) : 0, level >= 12 && level % 4 !== 0 && !rest, 0.32 * 0.006 ** t * (rest ? 2.5 : 1)];
};

const old = fs.existsSync(FILE) ? fs.readFileSync(FILE, 'utf8').split('\n').filter(Boolean) : [];
const known = new Set(old.map((line) => line.split(' ')[0].replaceAll('/', ''))), report = [];
const rate = (cells, n, count, wish) => {
  const [luck, size] = judge(cells, n);
  if (size > MOST || luck <= 0) return null;
  const kinds = new Set(cells.join('').toUpperCase().replace(/[.#]/g, '')).size;
  return { luck, size, off: Math.abs(Math.log(luck / wish)) + Math.max(0, Math.min(3, count) - kinds) * 0.3 };
};
for (let level = FROM; level <= TO; level++) {
  let [n, count, holes, crown, wish] = plan(level);
  let best = null;
  if (old[level - 1]) {
    const [rows, way] = old[level - 1].split(' ');
    const cells = [...rows.replaceAll('/', '')];
    if (cells.length === n * n) { const mark = rate(cells, n, count, wish); if (mark) best = { ...mark, line: old[level - 1] }; }
  }
  let until = Date.now() + (SECONDS * 1000) / (TO - FROM + 1);
  while (!best || (Date.now() < until && best.off > 0.05)) {
    if (!best && Date.now() > until) { count--; until = Date.now() + 500; }
    const made = make(n, count, holes, crown);
    if (!made) continue;
    const text = made.cells.join('');
    if (known.has(text)) continue;
    const mark = rate(made.cells, n, count, wish);
    if (!mark || (best && mark.off >= best.off)) continue;
    const rows = []; for (let y = 0; y < n; y++) rows.push(text.slice(y * n, y * n + n));
    known.add(text);
    best = { ...mark, line: `${rows.join('/')} ${made.way.map(([a, b]) => a.toString(36) + b.toString(36)).join('')}` };
  }
  old[level - 1] = best.line;
  report.push(`${level}:${best.luck.toFixed(4)}/${wish.toFixed(4)}`);
}
fs.writeFileSync(FILE, old.join('\n') + '\n');
console.log(report.join('  '));
