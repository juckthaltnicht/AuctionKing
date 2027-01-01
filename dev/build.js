/* Checks the package and writes dist/AuctionKing-<version>.zip */
'use strict';
const fs = require('fs'), path = require('path'), zlib = require('zlib');
const { zip } = require('./util.js');
const root = path.join(__dirname, '..'), addon = path.join(root, 'AuctionKing');

fs.copyFileSync(path.join(root, 'LICENSE'), path.join(addon, 'LICENSE.txt'));

const files = [], walk = (d) => { for (const e of fs.readdirSync(d, { withFileTypes: true })) { const p = path.join(d, e.name); if (e.isDirectory()) walk(p); else files.push(p); } };
walk(addon);
const allowed = /\.(lua|toc|tga|txt)$/; // no executables or scripts, as CurseForge requires
const odd = files.filter((f) => !allowed.test(f)); if (odd.length) throw new Error('not allowed in the package: ' + odd);
const toc = fs.readFileSync(path.join(addon, 'AuctionKing.toc'), 'utf8'), version = toc.match(/^## Version: (.+)$/m)[1].trim();
// Every change gets a new version, noted everywhere.
for (const [f, start] of [['CHANGELOG.txt', version], ['README.txt', 'AuctionKing ' + version]]) if (fs.readFileSync(path.join(addon, f), 'utf8').split(/\r?\n/)[0] !== start) throw new Error(f + ' does not start with ' + start);
for (const l of toc.split('\n').map((s) => s.trim()).filter((s) => s && s[0] !== '#')) if (!fs.existsSync(path.join(addon, l.replace(/\\/g, '/')))) throw new Error('missing ' + l);
const data = zip(files.map((f) => ({ name: path.relative(root, f).replace(/\\/g, '/'), data: new Uint8Array(fs.readFileSync(f)) })), (d) => new Uint8Array(zlib.deflateRawSync(d, { level: 9 })));
fs.mkdirSync(path.join(root, 'dist'), { recursive: true });
const out = path.join(root, 'dist', `AuctionKing-${version}.zip`); fs.writeFileSync(out, data);

// The companion is its own download: CurseForge takes no scripts, so it must never get into the add-on.
const tool = path.join(root, 'Companion'), parts = fs.readdirSync(tool).filter((f) => /\.(ps1|cmd|txt|png)$/.test(f));
if (!fs.readFileSync(path.join(tool, 'AuctionKing-Window.ps1'), 'utf8').includes(`$Version = '${version}'`)) throw new Error('the companion window has another version than ' + version);
const crlf = (b) => new Uint8Array(Buffer.from(b.toString('latin1').replace(/\r?\n/g, '\r\n'), 'latin1')); // Windows wants its line ends, wherever this is built
fs.writeFileSync(path.join(root, 'dist', `AuctionKing-Companion-${version}.zip`), zip(parts.map((f) => ({ name: 'AuctionKing-Companion/' + f, data: /\.png$/.test(f) ? new Uint8Array(fs.readFileSync(path.join(tool, f))) : crlf(fs.readFileSync(path.join(tool, f))) })), (d) => new Uint8Array(zlib.deflateRawSync(d, { level: 9 }))));
console.log(out, files.length + ' files', (data.length / 1024).toFixed(0) + ' KB');
