/* Draws every picture of the add-on from maths. No third-party artwork is used.
 * node dev/art.js [folder for a preview] */
'use strict';
const fs = require('fs'), path = require('path');
const { encodeTga, png } = require('./util.js');
const OUT = path.join(__dirname, '..', 'AuctionKing', 'Media');
const { sin, cos, abs, min, max, hypot, PI, atan2, floor, sqrt, exp } = Math;
const cl = (v, a = 0, b = 1) => (v < a ? a : v > b ? b : v), mix = (a, b, t) => a + (b - a) * t;
const smooth = (a, b, x) => { const t = cl((x - a) / (b - a)); return t * t * (3 - 2 * t); };
const rot = (x, y, a) => [x * cos(a) - y * sin(a), x * sin(a) + y * cos(a)];
const box = (x, y, w, h, r = 0) => { const a = abs(x) - w + r, b = abs(y) - h + r; return hypot(max(a, 0), max(b, 0)) + min(max(a, b), 0) - r; };
const seg = (x, y, ax, ay, bx, by, r) => { const px = x - ax, py = y - ay, qx = bx - ax, qy = by - ay, h = cl((px * qx + py * qy) / (qx * qx + qy * qy)); return hypot(px - qx * h, py - qy * h) - r; };
const poly = (x, y, v) => {
  let d = 1e9, s = 1;
  for (let i = 0, j = v.length - 1; i < v.length; j = i++) {
    const ex = v[j][0] - v[i][0], ey = v[j][1] - v[i][1], wx = x - v[i][0], wy = y - v[i][1], t = cl((wx * ex + wy * ey) / (ex * ex + ey * ey));
    d = min(d, (wx - ex * t) ** 2 + (wy - ey * t) ** 2);
    const a = y >= v[i][1], b = y < v[j][1], c = ex * wy > ey * wx; if ((a && b && c) || (!a && !b && !c)) s = -s;
  }
  return s * sqrt(d);
};
const ell = (x, y, a, b = a) => (hypot(x / a, y / b) - 1) * min(a, b);
const star = (x, y, n, R, r) => { const v = []; for (let i = 0; i < n * 2; i++) { const a = (i * PI) / n - PI / 2, q = i % 2 ? r : R; v.push([cos(a) * q, sin(a) * q]); } return poly(x, y, v); };
const heart = (x, y) => { x = abs(x); y = -y + 0.42; if (y + x > 1) return hypot(x - 0.25, y - 0.75) - 0.3536; return sqrt(min(x * x + (y - 1) ** 2, (x - 0.5 * max(x + y, 0)) ** 2 + (y - 0.5 * max(x + y, 0)) ** 2)) * Math.sign(x - y); };

/* f(x, y) in pixels -> [r, g, b, a] or a (white) or undefined */
const W3 = [255, 255, 255];
function tex(w, h, f, n = 4) {
  const px = new Uint8ClampedArray(w * h * 4);
  for (let j = 0; j < h; j++) for (let i = 0; i < w; i++) {
    let r = 0, g = 0, b = 0, a = 0;
    for (let q = 0; q < n * n; q++) { const v = f(i + (q % n + 0.5) / n, j + (floor(q / n) + 0.5) / n), c = typeof v === 'number' ? [255, 255, 255, v] : v; const k = cl(c[3]); r += c[0] * k; g += c[1] * k; b += c[2] * k; a += k; }
    const o = (j * w + i) * 4; if (a) { px[o] = r / a; px[o + 1] = g / a; px[o + 2] = b / a; } else px[o] = px[o + 1] = px[o + 2] = 255; px[o + 3] = (a / (n * n)) * 255;
  }
  return { px, w, h };
}
const save = (name, t) => { const f = path.join(OUT, name + '.tga'); fs.mkdirSync(path.dirname(f), { recursive: true }); fs.writeFileSync(f, encodeTga(t.px, t.w, t.h)); return t; };

/* ---- layered pictures, coordinates -1..1, y down ---- */
function render(size, draw) {
  const aa = 2 / size;
  return tex(size, size, (i, j) => {
    const x = (i / size) * 2 - 1, y = (j / size) * 2 - 1; let r = 0, g = 0, b = 0, a = 0;
    const put = (c, k) => { k = cl(k); if (k <= 0) return; const n = k + a * (1 - k); r = (c[0] * k + r * a * (1 - k)) / n; g = (c[1] * k + g * a * (1 - k)) / n; b = (c[2] * k + b * a * (1 - k)) / n; a = n; };
    const fill = (c, d, k = 1) => put(c, cl(0.5 - d / aa) * k);
    draw(x, y, { put, fill, line: (d) => fill(INK, d - 0.055), glow: (c, d, w, k = 1) => put(c, exp(-max(d, 0) / w) * k), grad: (c1, c2, d, y0 = -0.8, y1 = 0.8) => fill(mixc(c1, c2, cl((y - y0) / (y1 - y0))), d) });
    a *= 1 - smooth(0.93, 1, max(abs(x), abs(y))); return [r, g, b, a];
  }, 2);
}
const INK = [28, 22, 38], W = [255, 255, 255], mixc = (a, b, t) => [mix(a[0], b[0], t), mix(a[1], b[1], t), mix(a[2], b[2], t)];
const Y = [255, 214, 74], O = [255, 128, 40], R = [235, 64, 72];
/* ---- window: nine-slice panels and icons ---- */
const plain = (n, f) => tex(n, n, (i, j) => cl(f(i, j)), 1), rr = (r, S) => (i, j) => box(i - S / 2, j - S / 2, S / 2, S / 2, r), ring = (d, w) => abs(d) - w;
/* Grey pictures, coloured in the game. Light falls from above: the top is brighter and has a fine edge. */
const lit = (n, r, dark, edge) => tex(n, n, (i, j) => { const d = box(i - n / 2, j - n / 2, n / 2, n / 2, r), k = mix(1, dark, j / n) * 255 * (1 - edge) + 255 * edge * smooth(1.6, 0.4, -d) * smooth(n * 0.3, 0, j); return [k, k, k, 0.5 - d]; }, 2);
const rim = (n, r, low) => tex(n, n, (i, j) => { const d = box(i - n / 2, j - n / 2, n / 2, n / 2, r); return cl(0.5 - max(d, -d - 1.2)) * mix(1, low, j / n); }, 2);
save('ui/round', plain(32, (i, j) => 0.5 - rr(8, 32)(i, j)));
save('ui/border', rim(32, 8, 0.55));
save('ui/button', lit(32, 8, 0.86, 0.1));
save('ui/card', lit(64, 12, 0.7, 0.16));
save('ui/cardline', rim(64, 12, 0.35));
save('ui/pill', plain(16, (i, j) => 0.5 - rr(8, 16)(i, j)));
save('ui/circle', plain(64, (i, j) => 0.5 - (hypot(i - 32, j - 32) - 31)));
save('ui/shadow', plain(64, (i, j) => { const d = box(i - 32, j - 32, 12, 12, 8); return max(0, 1 - max(d, 0) / 19) ** 2.2; }));
save('ui/glow', plain(128, (i, j) => max(0, 1 - hypot(i - 64, j - 64) / 62) ** 2));
save('ui/fade', plain(64, (i) => max(0, 1 - i / 63) ** 1.4));
save('ui/rise', plain(64, (i, j) => max(0, 1 - j / 63) ** 1.3));
save('ui/slotmask', plain(64, (i, j) => 0.5 - box(i - 32, j - 32, 31, 31, 11)));
save('ui/slot', plain(64, (i, j) => 0.5 - max(box(i - 32, j - 32, 31, 31, 11), -box(i - 32, j - 32, 31, 31, 11) - 3.4)));
const ICONS = {
  close: (x, y) => { const [u, v] = rot(x, y, PI / 4); return min(box(u, v, 0.72, 0.085, 0.08), box(u, v, 0.085, 0.72, 0.08)); },
  check: (x, y) => min(seg(x, y, -0.55, 0.05, -0.15, 0.45, 0.1), seg(x, y, -0.15, 0.45, 0.6, -0.42, 0.1)),
  chevron: (x, y) => min(seg(x, y, -0.5, -0.22, 0, 0.28, 0.09), seg(x, y, 0, 0.28, 0.5, -0.22, 0.09)),
  trash: (x, y) => min(min(box(x, y + 0.5, 0.6, 0.07, 0.06), box(x, y + 0.66, 0.2, 0.09, 0.05)), max(box(x, y - 0.18, 0.46, 0.55, 0.12), -box(abs(x) - 0.17, y - 0.18, 0.05, 0.32, 0.04))),
  news: (x, y) => min(max(ell(x, y + 0.12, 0.5, 0.62), y - 0.4), box(x, y - 0.4, 0.68, 0.08, 0.07), max(hypot(x, y - 0.56) - 0.2, 0.52 - y), hypot(x, y + 0.76) - 0.11),
  gear: (x, y) => { const r = hypot(x, y), a = ((atan2(y, x) + PI) / (2 * PI)) * 8, k = abs((a % 1) - 0.5); return max(r - mix(0.8, 0.56, smooth(0.22, 0.34, k)), 0.25 - r); },
  buy: (x, y) => min(ring(hypot(x + 0.14, y + 0.14) - 0.5, 0.09), seg(x, y, 0.28, 0.28, 0.72, 0.72, 0.12)),
  sell: (x, y) => max(poly(x, y, [[-0.78, -0.72], [0.02, -0.72], [0.78, 0.06], [0.06, 0.78], [-0.78, -0.04]]) - 0.05, -(hypot(x + 0.4, y + 0.36) - 0.14)),
  mine: (x, y) => { const [u, v] = rot(x + 0.12, y + 0.14, PI / 4); return min(box(u, v, 0.26, 0.4, 0.06), box(u, abs(v) - 0.46, 0.36, 0.07, 0.05), box(u - 0.72, v, 0.5, 0.09, 0.07), box(x + 0.3, y - 0.76, 0.5, 0.08, 0.06)); },
  market: (x, y) => min(seg(x, y, -0.76, 0.46, -0.24, -0.06, 0.09), seg(x, y, -0.24, -0.06, 0.12, 0.24, 0.09), seg(x, y, 0.12, 0.24, 0.7, -0.44, 0.09), seg(x, y, 0.7, -0.44, 0.34, -0.42, 0.09), seg(x, y, 0.7, -0.44, 0.7, -0.08, 0.09)),
  craft: (x, y) => { const [u, v] = rot(x, y, -PI / 4); return min(box(u, v - 0.22, 0.1, 0.72, 0.08), max(box(u, v + 0.56, 0.5, 0.2, 0.08), -(box(u - 0.6, v + 0.86, 0.3, 0.2, 0.02)))); },
  lists: (x, y) => min(min(hypot(x + 0.62, y + 0.5) - 0.12, hypot(x + 0.62, y) - 0.12, hypot(x + 0.62, y - 0.5) - 0.12), box(x - 0.2, abs(abs(y) - 0.25) - 0.25, 0.54, 0.08, 0.07)),
  ledger: (x, y) => { const c = (cx, cy) => box(x - cx, y - cy, 0.36, 0.09, 0.09); return min(c(-0.42, 0.64), c(-0.42, 0.38), c(-0.42, 0.12), c(-0.42, -0.14), c(-0.42, -0.4), c(0.42, 0.64), c(0.42, 0.38), c(0.42, 0.12)); },
  scan: (x, y) => { const r = hypot(x, y), a = atan2(y, x), arc = abs(r - 0.62) - 0.09, cut = (k) => { const d = abs(((a - k + 3 * PI) % (2 * PI)) - PI); return (0.42 - d) * 0.62; }; return min(max(arc, cut(-0.35), cut(PI - 0.35)), poly(x, y, [[0.34, -0.1], [0.92, -0.1], [0.62, -0.5]].map(([p, q]) => [p, q + 0.1])), poly(x, y, [[-0.34, 0], [-0.92, 0], [-0.62, 0.4]])); },
  sync: (x, y) => min(hypot(x, y) - 0.17, ...[0.44, 0.76].map((r) => max(abs(hypot(x, y) - r) - 0.075, abs(y) - abs(x) * 0.85))),
  plus: (x, y) => min(box(x, y, 0.66, 0.1, 0.09), box(x, y, 0.1, 0.66, 0.09)),
  home: (x, y) => min(poly(x, y, [[0, -0.78], [0.84, -0.02], [-0.84, -0.02]]) - 0.04, max(box(x, y - 0.32, 0.56, 0.44, 0.08), -box(x, y - 0.5, 0.17, 0.3, 0.05))),
  up: (x, y) => poly(x, y, [[0, -0.5], [0.6, 0.42], [-0.6, 0.42]]) - 0.08,
  down: (x, y) => poly(x, y, [[0, 0.5], [-0.6, -0.42], [0.6, -0.42]]) - 0.08,
  bag: (x, y) => min(max(box(x, y - 0.24, 0.68, 0.52, 0.2), -box(x, y - 0.12, 0.7, 0.045, 0.01)), max(abs(hypot(x, y + 0.3) - 0.34) - 0.08, y + 0.24)),
  upgrades: (x, y) => { const s = max(box(x, y + 0.2, 0.66, 0.5, 0.12), -9), low = poly(x, y, [[-0.66, 0.1], [0.66, 0.1], [0, 0.86]]) - 0.04, up = min(poly(x, y, [[0, -0.42], [0.36, 0.02], [-0.36, 0.02]]) - 0.03, box(x, y - 0.16, 0.12, 0.24, 0.02)); return max(min(s, low), -up); },
  watch: (x, y) => { const r = hypot(x, y); return min(abs(r - 0.52) - 0.09, r - 0.15, box(abs(x) - 0.68, y, 0.18, 0.08, 0.06), box(x, abs(y) - 0.68, 0.08, 0.18, 0.06)); },
  coin: (x, y) => { const r = hypot(x, y); return min(abs(r - 0.7) - 0.1, box(x, y, 0.1, 0.34, 0.06)); },
  theme: (x, y) => { const r = hypot(x, y * 1.08); return max(r - 0.8, -(hypot(x - 0.34, y - 0.44) - 0.26), -min(hypot(x + 0.42, y + 0.02) - 0.13, hypot(x + 0.14, y + 0.42) - 0.13, hypot(x - 0.32, y + 0.34) - 0.13)); },
  players: (x, y) => { const one = (u, v, k) => min(hypot(u, v + 0.34 * k) - 0.25 * k, max(ell(u, v - 0.52 * k, 0.46 * k, 0.5 * k), v - 0.52 * k)); const front = one(x + 0.2, y, 1); return min(front, max(one(x - 0.44, y + 0.02, 0.78), -(front - 0.1))); },
  /* a hammer striking an anvil */
  mastercraft: (x, y) => { const [u, v] = rot(x - 0.02, y + 0.5, 0.5), anvil = min(max(poly(x, y, [[-0.86, 0.1], [0.62, 0.1], [0.62, 0.34], [0.2, 0.44], [0.2, 0.6], [-0.3, 0.6], [-0.3, 0.44], [-0.6, 0.3]]), -9), box(x + 0.05, y - 0.72, 0.5, 0.1, 0.04)); return min(anvil, max(min(box(u, v, 0.34, 0.17, 0.05), box(u - 0.62, v, 0.44, 0.065, 0.05)), -9), seg(x, y, -0.62, -0.12, -0.8, -0.26, 0.05), seg(x, y, -0.52, -0.3, -0.62, -0.5, 0.05)); },
  /* the kinds of goods, by the numbers of the game */
  cat0: (x, y) => { const glass = min(hypot(x, y - 0.26) - 0.54, box(x, y + 0.4, 0.2, 0.3, 0.02)); return min(max(glass, -max(glass + 0.13, y - 0.12, -y - 0.52)), box(x, y + 0.72, 0.28, 0.1, 0.05)); }, // potion
  cat1: (x, y) => { const sack = min(ell(x, y - 0.26, 0.64, 0.54), poly(x, y, [[-0.24, -0.4], [0.24, -0.4], [0.44, 0], [-0.44, 0]]) - 0.04), top = poly(x, y, [[-0.4, -0.82], [-0.14, -0.7], [0, -0.84], [0.14, -0.7], [0.4, -0.82], [0.24, -0.5], [-0.24, -0.5]]) - 0.02; return max(min(sack, top), -(box(x, y + 0.42, 0.5, 0.035, 0.01)), -(abs(hypot(x, y - 0.26) - 0.2) - 0.05)); }, // bag
  cat2: (x, y) => { const [u, v] = rot(x, y, PI / 4); return min(max(box(u, v + 0.24, 0.12, 0.72, 0.01), abs(u) * 0.7 - (v + 0.96) * 0.5), box(u, v - 0.46, 0.34, 0.075, 0.05), box(u, v - 0.68, 0.075, 0.2, 0.03), hypot(u, v - 0.92) - 0.11); }, // sword
  cat3: (x, y) => { const o = poly(x, y, [[-0.46, -0.6], [0.46, -0.6], [0.82, -0.16], [0, 0.78], [-0.82, -0.16]]) - 0.03; return max(o, -box(x, y + 0.14, 0.7, 0.04, 0.01), -min(seg(x, y, -0.3, -0.14, 0, 0.62, 0.035), seg(x, y, 0.3, -0.14, 0, 0.62, 0.035))); }, // gem
  cat4: (x, y) => { const o = min(max(box(x, y + 0.24, 0.62, 0.5, 0.1), -(ell(x, y + 0.86, 0.42, 0.24))), poly(x, y, [[-0.62, 0.2], [0.62, 0.2], [0, 0.86]]) - 0.02); return max(o, -box(x, y - 0.06, 0.045, 0.56, 0.01), -box(x, y + 0.1, 0.42, 0.045, 0.01)); }, // shield
  cat5: (x, y) => { const [u, v] = rot(x, y, 0.7), leaf = max(hypot(u + 0.42, v) - 0.76, hypot(u - 0.42, v) - 0.76); return min(max(leaf, -box(u, v - 0.1, 0.035, 0.5, 0.01)), box(u, v - 0.76, 0.05, 0.2, 0.04)); }, // leaf
  cat6: (x, y) => { const [u, v] = rot(x, y, PI / 4); return min(box(u, v, 0.055, 0.8, 0.02), poly(u, v, [[0, -1.02], [0.24, -0.6], [-0.24, -0.6]]) - 0.02, max(poly(abs(u), v, [[0, 0.44], [0.24, 0.66], [0.24, 0.98], [0, 0.76]]), -9)); }, // arrow
  cat7: (x, y) => { const bar = (p, q) => poly(x - p, y - q, [[-0.24, -0.2], [0.24, -0.2], [0.38, 0.2], [-0.38, 0.2]]) - 0.03; return min(bar(0, -0.32), bar(-0.44, 0.3), bar(0.44, 0.3)); }, // metal bars
  cat9: (x, y) => { const page = box(x + 0.02, y, 0.5, 0.6, 0.04), rolls = min(box(x - 0.1, y + 0.64, 0.6, 0.13, 0.12), box(x + 0.1, y - 0.64, 0.6, 0.13, 0.12)); return min(max(page, -min(box(x + 0.02, y + 0.22, 0.32, 0.045, 0.03), box(x + 0.02, y, 0.32, 0.045, 0.03), box(x + 0.12, y - 0.22, 0.22, 0.045, 0.03))), rolls); }, // scroll
  cat11: (x, y) => { const [u, v] = rot(x, y, 0.42), body = max(box(u, v - 0.22, 0.3, 0.6, 0.1), -box(u, v + 0.1, 0.32, 0.04, 0.01)), sh = (p) => min(box(u - p, v + 0.6, 0.04, 0.26, 0.02), poly(u - p, v, [[0, -0.98], [0.12, -0.74], [-0.12, -0.74]])); return min(body, sh(-0.19), sh(0.19), sh(0) ); }, // quiver
  cat12: (x, y) => min(poly(x, y, [[-0.2, -0.82], [0.2, -0.82], [0.1, 0.3], [-0.1, 0.3]]) - 0.05, hypot(x, y - 0.66) - 0.18), // quest
  cat15: (x, y) => { const key = min(ring(hypot(x + 0.4, y + 0.1) - 0.3, 0.1), box(x - 0.36, y + 0.1, 0.46, 0.08, 0.03), box(x - 0.68, y - 0.08, 0.075, 0.16, 0.02), box(x - 0.42, y - 0.05, 0.075, 0.13, 0.02)); return key; }, // key
  back: (x, y) => min(seg(x, y, 0.22, -0.52, -0.3, 0, 0.1), seg(x, y, -0.3, 0, 0.22, 0.52, 0.1)),
};
const iconShots = [];
for (const k in ICONS) iconShots.push(save('ui/icon-' + k, render(32, (x, y, L) => L.fill(W, ICONS[k](x, y)))));

/* ---- the hammer and the crown ---- */
const G1 = [255, 236, 158], G2 = [240, 146, 38], WOOD1 = [196, 116, 72], WOOD2 = [104, 48, 44], NIGHT1 = [58, 42, 118], NIGHT2 = [16, 13, 38];
/* a hammer around 0,0 with the head at the origin, turned by a, sized by k */
function hammer(L, x, y, a, k) {
  const [p, q] = rot(x, y, a), u = p / k, v = q / k, sc = (d) => d * k;
  const handle = box(u - 0.78, v, 0.66, mix(0.075, 0.11, cl((u - 0.2) / 1.2)), 0.07), grip = box(u - 1.32, v, 0.16, 0.13, 0.06), head = box(u, v, 0.27, 0.42, 0.06), caps = box(u, abs(v) - 0.47, 0.35, 0.1, 0.06), ringA = box(u, abs(v) - 0.27, 0.3, 0.035, 0.02);
  const all = min(handle, grip, head, caps);
  L.fill([10, 7, 22], sc(all) - 0.035);
  const side = cl((v + 0.13) / 0.26), wood = mixc(WOOD1, WOOD2, side);
  L.fill(wood, sc(handle)); L.fill(mixc([255, 214, 110], [190, 100, 30], side), sc(grip));
  const lightU = cl((u + 0.27) / 0.54), metal = mixc(mixc(G1, G2, lightU), [150, 72, 26], smooth(0.62, 1, lightU));
  L.fill(metal, sc(head)); L.fill(mixc([255, 250, 214], [214, 118, 34], cl((u + 0.35) / 0.7)), sc(caps)); L.fill([146, 76, 30], sc(ringA));
  L.put([255, 255, 255], smooth(0.05, 0, abs(u + 0.15)) * cl(0.5 - sc(max(head, caps) === head ? head : caps) * 90) * 0.55 * (abs(v) < 0.56 ? 1 : 0) * (min(head, caps) < 0 ? 1 : 0));
}
/* a crown around 0,0, two units wide */
const CROWN = [[-1, 0.6], [-1.08, -0.42], [-0.5, 0.06], [0, -0.78], [0.5, 0.06], [1.08, -0.42], [1, 0.6]];
function crown(L, x, y, a, k) {
  const [p, q] = rot(x, y, a), u = p / k, v = q / k, balls = min(hypot(u, v + 0.84) - 0.15, hypot(abs(u) - 1.1, v + 0.48) - 0.13), body = poly(u, v, CROWN), band = box(u, v - 0.52, 1.04, 0.17, 0.06), t = cl((u + 1.1) / 2.2);
  L.fill([10, 7, 22], min(body, band, balls) * k - 0.035);
  L.fill(mixc([255, 240, 160], [240, 150, 40], cl((v + 0.8) / 1.4)), body * k); L.fill(mixc([255, 226, 130], [196, 100, 30], t), band * k); L.fill([255, 244, 196], balls * k);
  L.fill([226, 62, 92], (hypot(u * 0.8, v - 0.52) - 0.11) * k); L.fill([112, 96, 240], (hypot((abs(u) - 0.58) * 0.8, v - 0.52) - 0.09) * k);
}
const logo = (n) => render(n, (x, y, L) => {
  const d = box(x, y, 0.92, 0.92, 0.34); L.fill(mixc(NIGHT1, NIGHT2, cl((y + 1) / 1.9)), d); if (d > 0.03) return;
  const inside = cl(0.5 - (d + 0.03) * 60);
  L.put([255, 160, 60], 0.6 * inside * exp(-hypot(x + 0.1, y - 0.05) / 0.5));
  for (let i = 0; i < 14; i++) { const [u, v] = rot(x + 0.1, y - 0.05, -(i * PI) / 7); L.put([255, 214, 130], inside * 0.2 * smooth(0.12 * u + 0.012, 0.02 * u, abs(v)) * smooth(0.1, 0.3, u) * smooth(1.3, 0.3, u)); }
  hammer(L, x + 0.17, y - 0.2, 0.52, 0.72);
  crown(L, x + 0.04 - 0.02, y + 0.42, 0, 0.34);
  L.fill([255, 196, 84], ring(d + 0.05, 0.026)); L.fill([255, 240, 190], max(ring(d + 0.05, 0.026), y + 0.35), 0.7);
});
save('logo', logo(128)); const big = logo(400); fs.writeFileSync(path.join(__dirname, 'logo-400.png'), png(big.px, 400, 400));

/* Title picture of the overview: a hammer over piles of gold. Fades out to the left. */
const coins = []; { let sd = 11; const rnd = () => ((sd = (sd * 16807) % 2147483647) / 2147483647); for (const [cx, n, s] of [[0.86, 2, 0.92], [1.44, 4, 1], [2.06, 6, 1.04], [2.68, 4, 1], [3.27, 8, 1.06]]) for (let i = 0; i < n; i++) coins.push([cx + (rnd() - 0.5) * 0.04, 0.84 - i * 0.105, 0.285 * s]); }
const hero = tex(512, 256, (i, j) => {
  const x = i / 128, y = (j / 256) * 2 - 1, aa = 1 / 128; let r = 0, g = 0, b = 0, a = 0; // x 0..4, y -1..1
  const X = x; const put = (c, k) => { k = cl(k); if (k <= 0) return; const n = k + a * (1 - k); r = (c[0] * k + r * a * (1 - k)) / n; g = (c[1] * k + g * a * (1 - k)) / n; b = (c[2] * k + b * a * (1 - k)) / n; a = n; };
  const fill = (c, d, k = 1) => put(c, cl(0.5 - d / aa) * k), L = { put, fill };
  put([255, 150, 50], 0.42 * max(0, 1 - hypot((x - 2.2) / 1.7, (y - 0.1) / 1)) ** 1.5); put([140, 90, 255], 0.34 * max(0, 1 - hypot((x - 3.1) / 1.2, (y + 0.5) / 0.9)) ** 1.5);
  for (let q = 0; q < 14; q++) { const an = -PI + 0.12 + q * 0.225, [u, v] = rot(x - 2.06, y - 0.12, -an); put([255, 206, 120], 0.1 * smooth(0.09 * u + 0.01, 0, abs(v)) * smooth(0.1, 0.3, u) * smooth(1.8, 0.4, u)); }
  for (const [cx, cy, cr] of coins) {
    const ry = cr * 0.34, top = ell(x - cx, y - cy, cr, ry), low = ell(x - cx, y - cy - 0.09, cr, ry), side = min(low, box(x - cx, y - cy - 0.045, cr, 0.045)), t = cl((x - cx + cr) / (2 * cr));
    fill([44, 20, 24], min(side, top) - 0.012); fill(mixc(mixc([255, 214, 110], [214, 122, 34], t), [140, 66, 26], smooth(0.7, 1, t) * 0.8), side); if (abs(((x - cx) / cr * 11 + 40) % 1 - 0.5) < 0.16) fill([150, 78, 28], max(side, -top), 0.55);
    fill(mixc([255, 238, 168], [246, 172, 62], t), top); fill([206, 120, 38], abs(ell(x - cx, y - cy, cr * 0.74, ry * 0.74)) - 0.008, 0.8);
  }
  hammer(L, x - 2.0, y + 0.36, -0.42, 0.74);
  crown(L, x - 1.44, y - 0.31, 0, 0.23);
  for (const [sx, sy, sr] of [[1.12, -0.5, 0.16], [3.2, -0.58, 0.2], [2.72, 0.28, 0.1], [0.88, 0.3, 0.1], [3.62, -0.1, 0.1]]) { const dx = abs(x - sx), dy = abs(y - sy); put([255, 246, 214], max(0, 1 - (sqrt(dx) + sqrt(dy)) / sqrt(sr)) * 2.2); }
  return [r, g, b, a * smooth(0, 0.6, x) * smooth(4, 3.45, x) * smooth(1, 0.94, y) * smooth(-1, -0.85, y)];
}, 2);
save('hero', hero);

/* ---- the pictures behind the window, one per theme (Core/Themes.lua) ----
 * Stretched over the whole window: x 0..1.57, y 0..1 down. Dark and soft, as text stands on them. The free places are
 * the column on the left, the strip at the top and the gaps between the cards. */
const noise = (() => { const g = Array.from({ length: 4096 }, (_, i) => { const s = sin(i * 127.1 + 311.7) * 43758.5453; return s - floor(s); }); const at = (i, j) => g[(((i * 57 + j * 131) % 4096) + 4096) % 4096]; return (x, y = 0) => { const i = floor(x), j = floor(y), u = smooth(0, 1, x - i), v = smooth(0, 1, y - j); return mix(mix(at(i, j), at(i + 1, j), u), mix(at(i, j + 1), at(i + 1, j + 1), u), v); }; })();
const cloud = (x, y) => noise(x, y) * 0.5 + noise(x * 2.1 + 9, y * 2.1) * 0.28 + noise(x * 4.3 + 3, y * 4.3 + 7) * 0.14 + noise(x * 8.7, y * 8.7 + 5) * 0.08;
const peaks = (x, f, s) => { let h = 0, a = 0.5; for (let k = 0; k < 5; k++) { h += a * (1 - abs(2 * noise(x * f + s, k * 7.3) - 1)); f *= 2.1; a *= 0.5; } return h; };
const sprinkle = (n, seed, f) => { let sd = seed; const r = () => ((sd = (sd * 16807) % 2147483647) / 2147483647); return Array.from({ length: n }, () => f(r)); };
const EDGE = 1 / 256; // one pixel
const scene = (id, draw) => save('theme-' + id, tex(512, 256, (i, j) => {
  let c = [0, 0, 0]; const x = (i / 512) * 1.571, y = j / 256;
  draw(x, y, { sky: (a, b, m) => { c = m && y > 0.5 ? mixc(m, b, y * 2 - 1) : mixc(a, m || b, m ? y * 2 : y); }, put: (k, a) => { c = mixc(c, k, cl(a)); }, fill: (k, d, a = 1) => { c = mixc(c, k, cl(0.5 - d / EDGE) * a); }, add: (k, a) => { if (a > 0) c = c.map((v, n) => v + k[n] * a); }, get: () => c });
  const q = noise(i * 3.7, j * 3.1) * 2 - 1; return [c[0] + q, c[1] + q, c[2] + q, 1]; // a little grain against steps in the colours
}, 2));
const spot = (x, y, px, py, r, p = 2) => max(0, 1 - hypot(x - px, y - py) / r) ** p;
const stars = sprinkle(110, 5, (r) => [r() * 1.57, r() * 0.62, 0.0015 + r() ** 3 * 0.0035, 0.25 + r() * 0.75]);
const starry = (x, y, L, k, tint) => { for (const [a, b, s, l] of stars) { const d = hypot(x - a, y - b); if (d < s * 5) L.add(tint, k * l * exp(-((d / s) ** 2) / 2)); } };

/* a golden city at night */
const HOUSES = sprinkle(34, 21, (r) => [r() * 1.62 - 0.02, 0.022 + r() * 0.03, 0.12 + r() * 0.2, r(), r()]);
const city = (x, y, L, base, k, c, lit) => {
  for (const [hx, w, h, roof, l] of HOUSES) {
    const X = (x - hx * 1) / k, Y = (y - base) / k, wall = box(X, Y + h / 2, w, h / 2, 0.001), top = roof > 0.62 ? poly(X, Y + h, [[0, -w * 3.4], [w * 1.25, 0.002], [-w * 1.25, 0.002]]) : roof > 0.35 ? max(hypot(X, Y + h) - w, Y + h) : box(X, Y + h + 0.006, w * 1.15, 0.008, 0.001);
    L.fill(c, min(wall, top) * k);
    if (lit && wall < -0.006) { const gx = (X / 0.013) % 1, a = floor(X / 0.013 + 40), b = floor(Y / 0.026 + 90), on = noise(a * 5.1 + hx * 90, b * 3.7) > 0.66; if (on) L.fill([232, 168, 76], box(((X / 0.013 + 40) % 1 - 0.5) * 0.013, ((Y / 0.026 + 90) % 1 - 0.5) * 0.026, 0.0024, 0.0046, 0.001) * k, 0.75 * l + 0.2); }
  }
};
scene('royal', (x, y, L) => {
  L.sky([13, 12, 34], [44, 26, 58], [28, 21, 62]); starry(x, y, L, 150, [1, 0.94, 0.86]);
  const c = cloud(x * 2.2 + 3, y * 5); L.put([84, 52, 122], smooth(0.5, 0.85, c) * 0.4 * smooth(0.9, 0.3, y));
  L.add([150, 84, 34], spot(x, y, 0.9, 1.02, 0.95, 2)); L.add([120, 84, 40], spot(x, y, 1.28, 0.2, 0.42, 2.4)); const m = hypot(x - 1.28, y - 0.2) - 0.085; L.fill([238, 200, 128], m); L.put([190, 140, 84], cl(0.5 - m / EDGE) * smooth(0.45, 0.8, cloud(x * 14, y * 14)) * 0.6);
  city(x + 0.21, y, L, 1.0, 1.35, [37, 25, 60], false); city(x, y, L, 1.02, 1, [17, 12, 34], true);
});
/* an old forest with fireflies */
const TREES = [[0.05, 0.05, 1], [0.27, 0.022, 0.9], [0.62, 0.03, 0.95], [0.93, 0.024, 0.9], [1.2, 0.036, 1], [1.5, 0.055, 1]], FLIES = sprinkle(38, 77, (r) => [r() * 1.57, 0.2 + r() * 0.78, 0.004 + r() * 0.006]);
const firs = (x, y, base, size, f, seed) => { const n = floor(x * f), one = (q) => { const h = size * (0.6 + 0.6 * noise(q * 3.3 + seed)), cx = (q + 0.5 + 0.5 * (noise(q * 5.7 + seed) - 0.5)) / f, v = (y - (base - h)) / h; if (v < 0) return hypot(x - cx, y - base + h); const step = (v * 6) % 1; return abs(x - cx) - h * 0.23 * (v * 0.75 + step * 0.22 * (0.4 + v)); }; return min(one(n - 1), one(n), one(n + 1), y > base ? base - y : 9); };
scene('emerald', (x, y, L) => {
  L.sky([12, 40, 36], [10, 30, 22], [24, 66, 50]); L.add([70, 130, 82], spot(x, y, 1.0, 0.1, 0.9, 2)); L.put([46, 98, 78], cloud(x * 3, y * 6) * 0.35);
  for (let k = 0; k < 5; k++) { const u = x - 0.62 - k * 0.17 + y * 0.42; L.add([96, 140, 84], 0.2 * smooth(0.045, 0, abs(u)) * (1 - y) ); }
  L.fill([22, 62, 48], firs(x, y, 0.86, 0.42, 9, 3)); L.put([44, 96, 74], 0.4 * smooth(0.35, 0.8, y) * cloud(x * 4, y * 9)); L.fill([13, 42, 33], firs(x + 0.1, y, 0.97, 0.5, 6, 11)); L.put([26, 66, 50], 0.35 * smooth(0.6, 1, y) * cloud(x * 5 + 4, y * 11));
  for (const [tx, w, h] of TREES) { const bend = 0.014 * sin(y * 5 + tx * 20), W = w * (0.72 + 0.5 * smooth(0.6, 1.05, y) ** 2 + 0.16 * smooth(0.3, 0, y)), d = abs(x - tx - bend) - W * 0.8; L.fill([6, 21, 17], d); L.fill([24, 60, 44], max(d, -d - 0.006, tx + bend - x), 0.5); }
  L.fill([5, 18, 14], 0.965 - 0.03 * noise(x * 7) - 0.012 * noise(x * 60) - y); L.fill([5, 18, 14], y - 0.03 - 0.055 * peaks(x, 5, 2));
  for (const [a, b, s] of FLIES) L.add([190, 230, 110], exp(-((hypot(x - a, y - b) / s) ** 2)) * 0.9 + 0.12 * exp(-hypot(x - a, y - b) / (s * 3)));
});
/* a mountain of fire */
const SPARKS = sprinkle(80, 9, (r) => [r() * 1.57, r(), 0.0016 + r() * 0.0028, r()]);
scene('ember', (x, y, L) => {
  L.sky([26, 11, 14], [96, 34, 16], [54, 20, 18]); L.add([150, 60, 18], spot(x, y, 1.08, 0.3, 0.8, 2)); const c = cloud(x * 2.4 + 5, y * 4 - x); L.put([20, 11, 13], smooth(0.42, 0.72, c) * 0.75 * smooth(0.95, 0.2, y)); L.add([120, 44, 12], smooth(0.5, 0.62, c) * smooth(0.72, 0.6, c) * 0.3 * smooth(0.8, 0.1, y));
  const u = x - 1.08, slope = 0.3 + max(0, abs(u) - 0.07) * 0.86 + 0.03 * (peaks(x, 7, 4) - 0.5), cone = slope - y; L.fill([30, 14, 14], cone);
  if (cone < 0) { for (const [o, w, s] of [[0.0, 0.013, 1], [-0.045, 0.009, 2.2], [0.05, 0.008, 3.1]]) { const p = o * (1 + (y - 0.3) * 5) + 0.05 * (noise(y * 9 + s * 7) - 0.5) + 0.02 * sin(y * 23 + s), d = abs(u - p) - w * (0.8 + y); L.add([200, 70, 14], 0.5 * exp(-max(d, 0) / 0.02)); L.fill([255, 176, 66], d, 0.95); } }
  L.add([255, 130, 40], 0.9 * exp(-hypot(u * 0.9, (y - 0.3) * 1.6) / 0.055));
  L.fill([20, 9, 11], 0.72 - 0.2 * peaks(x, 3.1, 8) + 0.09 - y); const low = 0.98 - 0.17 * peaks(x, 4.3, 31) - y; L.fill([10, 5, 7], low);
  if (low < -0.004) L.add([210, 74, 16], 0.75 * smooth(0.018, 0, abs(noise(x * 13, y * 15) - 0.5)) * smooth(0.45, 0.7, noise(x * 4 + 6, y * 4)));
  for (const [a, b, s, l] of SPARKS) L.add([255, 140, 50], exp(-((hypot(x - a, (y - b) * 0.8) / s) ** 2)) * (0.3 + l * 0.8));
});
/* northern lights over snowy mountains */
const FLAKES = sprinkle(90, 31, (r) => [r() * 1.57, r(), 0.0016 + r() * 0.0028, r()]);
const alp = (x, y, L, base, amp, f, s, dark, snow) => { const h = base - amp * peaks(x, f, s), d = h - y; if (d > EDGE) return; L.fill(dark, d); const X = x + (y - h) * 0.5 * (noise(x * 9, 4) - 0.5), side = smooth(-0.02, 0.03, peaks(X + 0.03, f, s) - peaks(X - 0.03, f, s)); L.put(snow, cl(0.5 - d / EDGE) * smooth(0.36 * amp + 0.05, 0.02, y - h + 0.13 * cloud(x * 26 + y * 8, y * 14)) * mix(0.9, 0.35, side)); };
scene('frost', (x, y, L) => {
  L.sky([8, 16, 40], [48, 92, 120], [16, 42, 74]); starry(x, y, L, 150, [0.86, 0.94, 1]);
  for (const [o, a, c, s] of [[0.3, 0.09, [60, 210, 170], 1.3], [0.2, 0.07, [110, 120, 240], 4.4], [0.4, 0.05, [70, 190, 220], 7.9]]) { const line = o + a * sin(x * 3.2 + s) + 0.04 * sin(x * 8.1 + s * 2), v = line - y, ray = 0.55 + 0.45 * noise(x * 46 + s * 9, y * 1.5); if (v > -0.03) L.add(c, 0.5 * ray * smooth(-0.03, 0.01, v) * exp(-max(v, 0) / 0.11)); }
  alp(x, y, L, 1.0, 0.5, 1.9, 3, [34, 66, 96], [118, 158, 188]); L.put([70, 116, 146], 0.3 * smooth(0.4, 0.9, y)); alp(x, y, L, 1.09, 0.44, 2.7, 17, [18, 40, 64], [150, 188, 212]); L.put([60, 100, 130], 0.22 * smooth(0.65, 1, y)); L.fill([9, 24, 38], firs(x, y, 1.0, 0.15, 24, 5));
  for (const [a, b, s, l] of FLAKES) L.add([200, 225, 245], exp(-((hypot(x - a, y - b) / s) ** 2)) * (0.2 + l * 0.6));
});
/* a circle of magic */
const SHARDS = [[0.12, 0.78, 0.07, 0.2], [0.3, 0.93, 0.045, -0.3], [0.05, 0.5, 0.035, -0.15], [1.47, 0.86, 0.075, 0.12], [1.33, 0.95, 0.045, 0.45], [0.62, 0.97, 0.04, 0.2]], MOTES = sprinkle(60, 41, (r) => [r() * 1.57, r(), 0.0018 + r() * 0.003, r()]);
scene('arcane', (x, y, L) => {
  L.sky([22, 10, 44], [36, 14, 54], [44, 18, 70]); starry(x, y, L, 120, [1, 0.86, 1]); const c = cloud(x * 2.6, y * 3.2 + 6); L.add([110, 40, 130], smooth(0.4, 0.85, c) * 0.55); L.add([30, 80, 140], smooth(0.45, 0.85, cloud(x * 2.2 + 11, y * 3)) * 0.45);
  const u = x - 1.08, v = y - 0.44, r = hypot(u, v), a = atan2(v, u), glow = [222, 130, 255], lines = (d, k) => { L.add(glow, k * cl(0.8 - d / EDGE)); L.add([130, 50, 190], k * 0.35 * exp(-max(d, 0) / 0.014)); };
  L.add([120, 44, 170], 0.55 * max(0, 1 - r / 0.6) ** 2);
  lines(abs(r - 0.42) - 0.0022, 0.62); lines(abs(r - 0.345) - 0.0016, 0.55); lines(abs(r - 0.17) - 0.0016, 0.5);
  { let d = 9; for (const o of [0, PI / 4]) { const [p, q] = rot(u, v, o); d = min(d, abs(max(abs(p), abs(q)) - 0.244)); } lines(d - 0.0015, 0.42); }
  { const n = 28, k = floor(((a + PI) / (2 * PI)) * n), m = ((k + 0.5) / n) * 2 * PI - PI, [p, q] = rot(u, v, -m), X = p - 0.383, Y = q, h = (z) => noise(k * 7.7 + z * 3.1); let d = min(seg(X, Y, -0.02, 0, 0.02, 0, 0.0014)); if (h(1) > 0.4) d = min(d, seg(X, Y, 0.02, 0, 0.004, 0.017, 0.0014)); if (h(2) > 0.45) d = min(d, seg(X, Y, 0, 0, -0.016, -0.016, 0.0014)); if (h(3) > 0.5) d = min(d, seg(X, Y, -0.02, 0, -0.006, 0.016, 0.0014)); if (h(4) > 0.6) d = min(d, seg(X, Y, 0.02, 0, 0.012, -0.016, 0.0014)); lines(d, 0.6); }
  for (const [sx, sy, s, o] of SHARDS) { const [p, q] = rot(x - sx, y - sy, o), d = poly(p / s, q / s, [[0, -1.7], [0.55, -0.6], [0.42, 0.9], [0, 1.5], [-0.42, 0.9], [-0.55, -0.6]]) * s; L.add([150, 70, 220], 0.4 * exp(-max(d, 0) / 0.03)); L.fill(p / s > 0.12 ? [92, 48, 142] : p / s > -0.28 ? [164, 98, 214] : [122, 66, 176], d); }
  for (const [mx, my, s, l] of MOTES) L.add([190, 150, 255], exp(-((hypot(x - mx, y - my) / s) ** 2)) * (0.3 + l * 0.7));
});
/* a castle in the morning */
const flag = (x, y, px, py, s, dir) => { const u = ((x - px) / s) * dir, v = (y - py) / s; return min(box(x - px, y - py - s * 0.5, 0.0018, s * 0.75, 0), max(-u, u - 1, abs(v + 0.02 - 0.06 * sin(u * 6) - 0.02) - 0.24 * (1 - u * 0.75)) * s); };
const tower = (x, y, cx, top, w, base = 1.1) => { const u = x - cx, wall = box(u, y - (top + base) / 2, w, (base - top) / 2, 0), head = box(u, y - top - 0.012, w * 1.28, 0.02, 0.002), teeth = max(box(u, y - top + 0.018, w * 1.28, 0.014, 0), 0.0042 - abs((((u + 9) / (w * 0.64)) % 1) - 0.5) * w * 0.64 ); return min(wall, head, teeth); };
const roofed = (x, y, cx, top, w) => min(box(x - cx, y - (top + 1.1) / 2, w, (1.1 - top) / 2, 0), poly(x - cx, y - top, [[0, -w * 3.6], [w * 1.35, 0.004], [-w * 1.35, 0.004]]));
scene('lion', (x, y, L) => {
  L.sky([12, 26, 66], [120, 116, 124], [34, 66, 126]); L.add([190, 150, 70], spot(x, y, 0.62, 0.86, 0.95, 2.2)); { const a = atan2(y - 0.92, x - 0.62); L.add([130, 110, 60], 0.2 * smooth(0.5, 0.9, noise(a * 7 + 30)) * max(0, 1 - hypot(x - 0.62, y - 0.92) / 1.1)); }
  L.put([112, 134, 178], smooth(0.5, 0.8, cloud(x * 2 + 1, y * 7)) * 0.4 * smooth(0.95, 0.4, y)); L.fill([44, 68, 116], 0.9 - 0.24 * peaks(x, 2.2, 12) - y); L.put([110, 120, 150], 0.22 * smooth(0.6, 0.95, y));
  const back = min(roofed(x, y, 0.98, 0.52, 0.032), roofed(x, y, 1.5, 0.5, 0.034), tower(x, y, 1.24, 0.42, 0.062)), front = min(tower(x, y, 1.09, 0.62, 0.045), tower(x, y, 1.4, 0.6, 0.048), tower(x, y, 1.24, 0.74, 0.19), roofed(x, y, 1.24, 0.3, 0.03), tower(x, y, 0.09, 0.7, 0.07), roofed(x, y, 0.23, 0.76, 0.028));
  L.fill([30, 50, 94], back); L.fill([212, 168, 80], min(flag(x, y, 1.24, 0.17, 0.05, 1), flag(x, y, 0.98, 0.385, 0.036, 1), flag(x, y, 1.5, 0.36, 0.036, -1), flag(x, y, 0.09, 0.6, 0.05, 1))); L.fill([15, 27, 58], front);
  for (const [wx, wy] of [[1.09, 0.72], [1.4, 0.7], [1.24, 0.52], [1.24, 0.36], [0.09, 0.8], [1.16, 0.84], [1.32, 0.84], [0.23, 0.84]]) { const d = min(box(x - wx, y - wy, 0.005, 0.012, 0), hypot(x - wx, y - wy + 0.012) - 0.005); L.add([170, 110, 30], 0.4 * exp(-max(d, 0) / 0.012)); L.fill([255, 208, 120], d); }
  L.fill([9, 17, 38], 0.985 - 0.05 * noise(x * 4) - 0.02 * noise(x * 13) - y);
});
/* a war camp under a red sun */
const POLES = [[0.1, 0.42, 0.075, 1], [0.36, 0.66, 0.045, 1], [1.02, 0.6, 0.05, -1], [1.44, 0.36, 0.085, -1]];
scene('warband', (x, y, L) => {
  L.sky([38, 10, 14], [150, 54, 30], [92, 24, 22]); const s = hypot(x - 0.82, y - 0.5) - 0.2; L.add([150, 50, 24], 0.9 * exp(-max(s, 0) / 0.16)); L.fill([236, 112, 62], s, 0.9); L.put([70, 18, 20], smooth(0.44, 0.76, cloud(x * 2 + 8, y * 8)) * 0.65);
  L.fill([74, 24, 22], 0.84 - 0.2 * peaks(x, 1.6, 5) - y); L.put([140, 56, 36], 0.25 * smooth(0.6, 0.95, y)); L.fill([44, 14, 16], 0.95 - 0.2 * peaks(x, 2.6, 19) - y);
  for (const [px, top, w, dir] of POLES) {
    const u = x - px, v = y - top; L.fill([20, 8, 9], min(box(u, y - (top + 1) / 2 + 0.03, 0.006, (1 - top) / 2 + 0.03, 0.002), box(u, v, w * 1.2, 0.006, 0.002), poly(u, v + 0.05, [[0, -0.045], [0.014, 0], [-0.014, 0]])));
    const wave = 0.006 * sin(v * 22 + px * 9), cloth = max(abs(u - wave) - w, -v, v - w * 3.4 - 0.5 * w * abs((((u - wave) / w + 9) * 1.5 % 1) - 0.5) * 2 ); L.fill([122, 24, 26], cloth); L.fill([168, 46, 36], max(cloth, -cloth - 0.006)); if (cloth < 0) { const p = (u - wave) / w, q = (v - w * 1.5) / w; let claw = 9; for (const o of [-0.42, 0, 0.42]) { const t = cl((q + 0.75 - abs(o) * 0.4) / 1.5), mid = o + 0.22 - 0.44 * t + 0.1 * sin(t * PI); claw = min(claw, abs(p - mid) - 0.13 * sin(t * PI)); } L.fill([226, 172, 96], claw * w); } // three claw marks
  }
  { const n = floor(x * 26); let d = 9; for (const k of [n - 1, n, n + 1]) { const cx = (k + 0.5) / 26, h = 0.1 + 0.055 * noise(k * 3.7), lean = (noise(k * 9.1) - 0.5) * 0.35, X = x - cx - (1 - y) * lean * 0.4; d = min(d, max(abs(X) - 0.0135, 1 - h - y + abs(X) * 3)); } L.fill([15, 6, 8], d); L.fill([15, 6, 8], abs(y - 0.95) - 0.006); }
  for (const [a, b, r, l] of SPARKS) L.add([255, 120, 60], exp(-((hypot(x - a, y - b) / r) ** 2)) * l * 0.8);
});
/* a warm evening in the tavern */
const LAMPS = [[0.3, 0.2, 1], [0.86, 0.12, 0.8], [1.36, 0.26, 1.1]], BOTTLES = sprinkle(30, 63, (r) => [r(), r(), r()]);
scene('tavern', (x, y, L) => {
  const n = floor(x / 0.112), u = (x / 0.112) % 1, grain = cloud(x * 60 + n * 17, y * 3 + n * 5) * 0.7 + 0.3 * noise(x * 160, y * 6 + n * 3), tone = 0.72 + 0.4 * noise(n * 4.3); L.put(mixc([54, 34, 20], [96, 62, 35], grain).map((v) => v * tone), 1); L.put([16, 10, 7], smooth(0.05, 0, min(u, 1 - u)) * 0.9);
  const ox = x < 0.8 ? 0 : 0.86, s = 0.7, inside = x > ox + 0.02 && x < ox + s; // two shelves with bottles, jugs and mugs
  for (const [sy, o] of [[0.62, 0], [0.86, 14]]) {
    const k = floor((x - ox) / 0.052); for (const q of [k - 1, k, k + 1]) { if (q < 1 || q > 12) continue; const b = BOTTLES[(q + o + (ox ? 5 : 0)) % 30], cx = ox + (q + 0.5) * 0.052, h = 0.06 + b[0] * 0.06, w = 0.013 + b[1] * 0.007, X = x - cx, Y = y - sy; if (b[2] < 0.18) continue; const body = box(X, Y + h / 2, w, h / 2, 0.006), neck = b[2] > 0.5 ? box(X, Y + h + 0.014, w * 0.36, 0.024, 0.002) : max(ring(hypot(X - w * 1.2, Y + h / 2) - w * 0.8, 0.003), 0), c = b[2] > 0.8 ? [58, 96, 62] : b[2] > 0.5 ? [116, 52, 34] : [130, 92, 54]; const d = min(body, neck); L.fill(c.map((v) => v * 0.75), d); L.put([235, 190, 120], cl(0.5 - d / EDGE) * smooth(0.0035, 0, abs(X + w * 0.5)) * 0.5); }
    if (inside) { L.fill([38, 24, 14], box(y - sy - 0.011, 0, 0.011, 1, 0)); L.put([150, 100, 56], smooth(0.004, 0, abs(y - sy - 0.002)) * 0.6); }
  }
  let light = 0.34; for (const [lx, ly, k] of LAMPS) light += 1.0 * k * max(0, 1 - hypot((x - lx) * 0.95, y - ly) / 0.62) ** 2; const c = L.get(); L.put(c.map((v, i) => v * light * [1.1, 0.95, 0.78][i]), 1);
  for (const [lx, ly, k] of LAMPS) { const X = x - lx, Y = y - ly, w = 0.034 * k; L.fill([14, 9, 6], box(X, (Y - 1.6 * w) / 2 - ly / 2 + 0.0, 0.0018, max(0.001, ly / 2 - 0.4 * w), 0) > 0 && Y < -1.6 * w && abs(X) < 0.002 ? -1 : 1); L.add([200, 120, 40], 0.55 * k * exp(-hypot(X, Y) / 0.07)); const g = box(X, Y, w, w * 1.3, 0.006); L.fill([255, 200, 110], g); L.fill([255, 240, 190], ell(X, Y + 0.2 * w, w * 0.34, w * 0.7)); L.fill([20, 12, 8], min(box(X, Y - w * 1.4, w * 1.25, w * 0.2, 0.002), box(X, Y + w * 1.35, w * 1.2, w * 0.18, 0.002), poly(X, Y + w * 1.4, [[0, -w * 0.9], [w, 0], [-w, 0]]), max(abs(abs(X) - w) - 0.0022, abs(Y) - w * 1.3), max(abs(X) - 0.0016, abs(Y) - w * 1.3))); }
});

if (process.argv[2]) {
  const cols = 8, w = 32 * cols, h = 32 * Math.ceil(iconShots.length / cols), px = new Uint8ClampedArray(w * h * 4);
  for (let i = 0; i < px.length; i += 4) { px[i] = 24; px[i + 1] = 33; px[i + 2] = 37; px[i + 3] = 255; }
  iconShots.forEach((t, n) => { for (let y = 0; y < 32; y++) for (let x = 0; x < 32; x++) { const a = t.px[(y * 32 + x) * 4 + 3] / 255, o = ((Math.floor(n / cols) * 32 + y) * w + (n % cols) * 32 + x) * 4; for (let c = 0; c < 3; c++) px[o + c] += (255 - px[o + c]) * a; } });
  fs.writeFileSync(path.join(process.argv[2], 'icons.png'), png(px, w, h));
  const hx = hero.px.slice(); for (let o = 0; o < hx.length; o += 4) { const a = hx[o + 3] / 255; for (let c = 0; c < 3; c++) hx[o + c] = [20, 21, 34][c] * (1 - a) + hx[o + c] * a; hx[o + 3] = 255; } fs.writeFileSync(path.join(process.argv[2], 'hero.png'), png(hx, 512, 256));
}
