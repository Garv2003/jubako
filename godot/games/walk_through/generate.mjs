// Makes floors.txt, one floor a line: the floor, how many lines the plan has,
// the shortest plan, and the length of the shortest plain list.
//
// A tool, not a part of the game. The search is too heavy for GDScript, so it
// runs with plain Node 18 or newer, nothing to install, from godot/:
//   node games/walk_through/generate.mjs [seconds]
// Afterwards run the checks of walk_through: they play every plan again.
//
// . floor   _ nothing   # crate   o lamp   > v < ^ the robot
// A plan has lines of up to six orders, each done one to six times:
//   S step   J jump over one square   L R quarter turns
// The number of orders counts, whatever the times say. It ends at the moment
// the last lamp is lit; a step to where nobody can stand is wrong.
import fs from 'node:fs';
import { fileURLToPath } from 'node:url';

const SECONDS = +(process.argv[2] || 60);
const FILE = fileURLToPath(new URL('floors.txt', import.meta.url));
const LEVELS = 80, WIDE = 7, HIGH = 5, LONG = 6, TIMES = 6;
let seed = +(process.argv[3] || 7);
const rnd = () => { seed |= 0; seed = (seed + 0x6d2b79f5) | 0; let t = Math.imul(seed ^ (seed >>> 15), 1 | seed); t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t; return ((t ^ (t >>> 14)) >>> 0) / 4294967296; };
const int = (a, b) => a + Math.floor(rnd() * (b - a + 1));
const pick = (list) => list[int(0, list.length - 1)];
const DX = [1, 0, -1, 0], DY = [0, 1, 0, -1];

const FIRST = [
  // The first three know no times, the first two no jump either.
  ['>.o', 1, 'SS1'], ['>.o/__./__o', 1, 'SSRSS1'], ['>.#.o', 1, 'SJS1'], ['>.o..o', 1], ['>.____/_o.___/__o.__/___o._/____o.', 1],
];

function read(text) {
  const rows = text.split('/'), w = rows[0].length, h = rows.length, tiles = rows.join('');
  const lamps = [], land = new Int8Array(w * h);
  let at = 0, dir = 0;
  [...tiles].forEach((t, i) => {
    land[i] = t === '_' || t === '#' ? 0 : 1;
    if (t === 'o') lamps.push(i);
    if ('>v<^'.includes(t)) { at = i; dir = '>v<^'.indexOf(t); }
  });
  const bit = new Int32Array(w * h); lamps.forEach((l, i) => { bit[l] = 1 << i; });
  return { w, h, land, bit, all: (1 << lamps.length) - 1, at, dir, lamps: lamps.length };
}

// A state is one number: square, way and lamps. -1 is a wrong step, -2 done.
function act(m, state, order) {
  const mask = state >> 8, dir = (state >> 6) & 3, at = state & 63;
  if (order === 0 || order === 1) {
    const far = order + 1, x = (at % m.w) + DX[dir] * far, y = Math.floor(at / m.w) + DY[dir] * far;
    if (x < 0 || y < 0 || x >= m.w || y >= m.h) return -1;
    const to = y * m.w + x;
    if (!m.land[to]) return -1;
    const now = mask | m.bit[to];
    return now === m.all ? -2 : (now << 8) | (dir << 6) | to;
  }
  return (mask << 8) | (((dir + (order === 2 ? 3 : 1)) & 3) << 6) | at;
}
const NAMES = 'SJLR';

function plain(m) {
  let line = [(m.dir << 6) | m.at]; const seen = new Set(line);
  for (let t = 1; line.length; t++) {
    const next = [];
    for (const s of line) for (let o = 0; o < 4; o++) { const to = act(m, s, o); if (to === -2) return t; if (to >= 0 && !seen.has(to)) { seen.add(to); next.push(to); } }
    line = next;
  }
  return -1;
}

function solve(m, lines, most) {
  const start = (m.dir << 6) | m.at;
  // reach[l][c]: states after l lines of c orders in all, with their plans.
  const reach = Array.from({ length: lines + 1 }, () => Array.from({ length: most + 1 }, () => new Map()));
  reach[0][0].set(start, '');
  let won = null;
  for (let c = 1; c <= most; c++) {
    for (let l = 1; l <= lines; l++) {
      const known = reach[l], here = known[c];
      const fresh = (s) => { for (let k = 0; k <= c; k++) if (known[k].has(s)) return false; return true; };
      for (let len = 1; len <= Math.min(LONG, c); len++) for (const [from, plan] of reach[l - 1][c - len]) {
        const body = [];
        const go = (state, depth) => {
          if (depth === len) {
            let s = state;
            for (let times = 1; ; times++) {
              if (fresh(s)) here.set(s, `${plan}${plan ? ',' : ''}${body.map((o) => NAMES[o]).join('')}${times}`);
              if (times === TIMES) return;
              for (const o of body) { s = act(m, s, o); if (s < 0) break; }
              if (s === -2) { won = `${plan}${plan ? ',' : ''}${body.map((o) => NAMES[o]).join('')}${times + 1}`; return; }
              if (s === -1) return;
            }
          }
          for (let o = 0; o < 4; o++) {
            const last = body[depth - 1];
            if ((o === 2 && (last === 3 || last === 2)) || (o === 3 && last === 2) || (o === 3 && last === 3 && body[depth - 2] === 3)) continue;
            const to = act(m, state, o);
            if (to === -1) continue;
            body[depth] = o; body.length = depth + 1;
            if (to === -2) { if (depth + 1 === len) won = `${plan}${plan ? ',' : ''}${body.map((k) => NAMES[k]).join('')}1`; }
            else go(to, depth + 1);
            body.length = depth;
            if (won) return;
          }
        };
        go(from, 0);
        if (won) return [won, c];
      }
    }
  }
  return null;
}

// Starts with a plan and builds the floor round its walk.
function random(lines, cost) {
  const parts = [];
  let left = cost;
  for (let l = 0; l < lines; l++) { const n = l === lines - 1 ? left : int(1, Math.min(LONG, left - (lines - 1 - l))); if (n < 1 || n > LONG) return null; left -= n; parts.push(n); }
  let x = 0, y = 0, d = int(0, 3);
  const d0 = d, visited = new Map([['0,0', 0]]), over = new Set(), line = [[0, 0]];
  for (const n of parts) {
    const body = Array.from({ length: n }, () => pick([0, 0, 0, 1, 2, 3, 0, 1, 2, 3]));
    const times = n === 1 ? int(1, 5) : pick([1, 2, 2, 3, 3, 4, 5]);
    for (let t = 0; t < times; t++) for (const o of body) {
      if (o < 2) {
        if (o === 1) over.add(`${x + DX[d]},${y + DY[d]}`);
        x += DX[d] * (o + 1); y += DY[d] * (o + 1);
        visited.set(`${x},${y}`, line.length); line.push([x, y]);
      } else d = (d + (o === 2 ? 3 : 1)) & 3;
    }
  }
  const xs = line.map((p) => p[0]), ys = line.map((p) => p[1]);
  const x0 = Math.min(...xs), y0 = Math.min(...ys), w = Math.max(...xs) - x0 + 1, h = Math.max(...ys) - y0 + 1;
  if (w > WIDE || h > HIGH || w * h < 6 || line.length < 4) return null;
  const tiles = Array.from({ length: h }, () => new Array(w).fill('_'));
  for (const [px, py] of line) tiles[py - y0][px - x0] = '.';
  for (const key of over) { const [px, py] = key.split(',').map(Number); if (tiles[py - y0]?.[px - x0] === '_') tiles[py - y0][px - x0] = rnd() < 0.7 ? '#' : '_'; }
  const end = line[line.length - 1];
  const spots = [...visited.keys()].filter((k) => k !== '0,0' && k !== `${end}`);
  const lamps = [`${end}`];
  const wish = int(1, Math.min(6, Math.max(1, Math.floor(spots.length * 0.7))));
  while (lamps.length < wish && spots.length) lamps.push(spots.splice(int(0, spots.length - 1), 1)[0]);
  if (lamps.includes('0,0')) return null;
  for (const key of lamps) { const [px, py] = key.split(',').map(Number); tiles[py - y0][px - x0] = 'o'; }
  // A few false ways.
  const extra = int(0, 3);
  for (let i = 0; i < extra; i++) { const ex = int(0, w - 1), ey = int(0, h - 1); if (tiles[ey][ex] === '_') tiles[ey][ex] = '.'; }
  tiles[-y0][-x0] = '>v<^'[d0];
  return tiles.map((r) => r.join('')).join('/');
}

const wishes = (level) => {
  const t = (level - 6) / (LEVELS - 6), rest = level % 5 === 0 ? 1 : 0;
  return { lines: level < 24 ? 2 : 3, par: Math.max(2, Math.round(3 + 5.2 * t ** 0.8) - rest) };
};
const kinds = new Map();
for (let level = 6; level <= LEVELS; level++) { const { lines, par } = wishes(level); kinds.set(`${lines} ${par}`, []); }
const known = new Set();
const each = (SECONDS * 1000) / kinds.size;
for (const [key, pool] of kinds) {
  const [lines, par] = key.split(' ').map(Number), until = Date.now() + each;
  while (Date.now() < until) {
    const text = random(int(1, lines), par + int(0, 1));
    if (!text || known.has(text)) continue;
    known.add(text);
    const m = read(text);
    const list = plain(m);
    if (list < par + 2) continue;
    // A plain list always fits, too.
    if (list > lines * LONG) continue;
    const found = solve(m, lines, par);
    if (!found || found[1] !== par) continue;
    const used = found[0].split(',').length;
    const orders = new Set(found[0].replace(/[\d,]/g, '')).size;
    pool.push({ text, lines, plan: found[0], list, score: list * 0.5 + used * 2 + orders * 1.5 + m.lamps * 0.3 });
  }
  pool.sort((a, b) => a.score - b.score);
  console.error(key, pool.length, pool[0]?.score, pool[pool.length - 1]?.score);
}
const out = [];
for (const [text, lines, plan] of FIRST) { const m = read(text); out.push(`${text} ${lines} ${plan ?? solve(m, lines, 6)[0]} ${plain(m)}`); }
const taken = new Set();
for (let level = 6; level <= LEVELS; level++) {
  const { lines, par } = wishes(level), pool = kinds.get(`${lines} ${par}`).filter((o) => !taken.has(o.text));
  // Within a kind from easy to hard, never the very same walk twice.
  const same = []; for (let k = 6; k <= LEVELS; k++) { const o = wishes(k); if (o.lines === lines && o.par === par) same.push(k); }
  const at = Math.floor(((same.indexOf(level) + 0.5) / same.length) * pool.length * 0.9 + pool.length * 0.08);
  const one = pool[Math.min(at, pool.length - 1)];
  if (!one) { console.error('none for', level, lines, par); process.exit(1); }
  taken.add(one.text);
  out.push(`${one.text} ${one.lines} ${one.plan} ${one.list}`);
}
fs.writeFileSync(FILE, out.join('\n') + '\n');
