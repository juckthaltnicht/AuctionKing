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

if (process.argv[2]) {
  const cols = 8, w = 32 * cols, h = 32 * Math.ceil(iconShots.length / cols), px = new Uint8ClampedArray(w * h * 4);
  for (let i = 0; i < px.length; i += 4) { px[i] = 24; px[i + 1] = 33; px[i + 2] = 37; px[i + 3] = 255; }
  iconShots.forEach((t, n) => { for (let y = 0; y < 32; y++) for (let x = 0; x < 32; x++) { const a = t.px[(y * 32 + x) * 4 + 3] / 255, o = ((Math.floor(n / cols) * 32 + y) * w + (n % cols) * 32 + x) * 4; for (let c = 0; c < 3; c++) px[o + c] += (255 - px[o + c]) * a; } });
  fs.writeFileSync(path.join(process.argv[2], 'icons.png'), png(px, w, h));
  const hx = hero.px.slice(); for (let o = 0; o < hx.length; o += 4) { const a = hx[o + 3] / 255; for (let c = 0; c < 3; c++) hx[o + c] = [20, 21, 34][c] * (1 - a) + hx[o + c] * a; hx[o + 3] = 255; } fs.writeFileSync(path.join(process.argv[2], 'hero.png'), png(hx, 512, 256));
}
