// Kontrola stromu: node docs/tree-check/overlap_check.js   (čte src/ReplicatedStorage/StromData.luau, spustí ho a změří skutečné pozice)
// Uzel = kruh s obrysem, pod ním pilulka s cenou (120 px) a jméno (190 px, u vrcholu 222 px) ve všech polohách, které mu dává StromVzhled.
"use strict";
const fs = require("fs"), path = require("path"), L = require("./mini_luau.js");
const src = f => fs.readFileSync(path.join(__dirname, "../../src/ReplicatedStorage", f), "utf8");
const D = L.run(src("StromData.luau"), "StromData").value, g = L.R.get, call = (f, ...a) => L.R.call(f, a)[0];
const arr = t => { const r = []; for (let i = 1; i <= L.R.len(t); i++) r.push(t.m.get(i)); return r; };
const PAN = 1150, GAP = 4, UNIT = g(D, "UNIT"), START = g(D, "START_POINTS");
let bad = 0; const say = m => { bad++; console.log("CHYBA:", m); };
const nodes = arr(g(D, "NODES")).map(n => { const s = g(n, "size"), d = g(g(D, "SIZES"), s), R = d / 2, x = g(n, "position").x, y = g(n, "position").y, w = s === 3 ? 222 : 190; return { id: g(n, "id"), branch: g(n, "branch"), name: g(n, "name"), icon: g(n, "icon"), text: g(n, "text"), price: g(n, "price"), level: g(n, "level"), size: s, x, y, r: R + (s >= 3 ? 8 : 6), links: arr(g(n, "links")), effects: g(n, "effects").m, raw: n, boxes: s === 0 ? [] : [[x - w / 2, x + w / 2, y + R + 8, y + R + 41], [x - 60, x + 60, y + R - 11, y + R + 15]] }; });
const by = Object.fromEntries(nodes.map(n => [n.id, n]));
const rr = (a, b) => Math.max(Math.max(a[0], b[0]) - Math.min(a[1], b[1]), Math.max(a[2], b[2]) - Math.min(a[3], b[3])); // mezera
const cr = (c, b) => Math.hypot(c.x - Math.max(b[0], Math.min(b[1], c.x)), c.y - Math.max(b[2], Math.min(b[3], c.y))) - c.r;
let least = Infinity, pair = "";
for (let i = 0; i < nodes.length; i++) for (let j = i + 1; j < nodes.length; j++) {
	const a = nodes[i], b = nodes[j]; let m = Math.hypot(a.x - b.x, a.y - b.y) - a.r - b.r;
	for (const p of a.boxes) { m = Math.min(m, cr(b, p)); for (const q of b.boxes) m = Math.min(m, rr(p, q)); }
	for (const p of b.boxes) m = Math.min(m, cr(a, p));
	if (m < least) { least = m; pair = `${a.id} / ${b.id}`; } if (m < GAP) say(`${a.id} a ${b.id} mají mezeru jen ${m.toFixed(1)} px`);
}
const far = Math.max(...nodes.map(n => Math.max(Math.abs(n.x), Math.abs(n.y)))); if (far > PAN) say("uzel mimo PAN_LIMIT");
let edges = 0, longest = 0, near = Infinity; const E = arr(g(D, "EDGES")).map(e => arr(e));
const dist = (p, a, b) => { const dx = b.x - a.x, dy = b.y - a.y, t = Math.max(0, Math.min(1, ((p.x - a.x) * dx + (p.y - a.y) * dy) / (dx * dx + dy * dy))); return Math.hypot(p.x - a.x - t * dx, p.y - a.y - t * dy); };
const paths = E.map(([i, j]) => arr(call(g(D, "curve"), by[i].raw, by[j].raw)).map(p => ({ x: p.x, y: p.y })));
if (process.argv[2]) fs.writeFileSync(process.argv[2], JSON.stringify({ unit: UNIT, nodes: nodes.map(n => ({ id: n.id, branch: n.branch, size: n.size, x: n.x, y: n.y })), edges: E.map((e, i) => ({ ids: e, points: paths[i] })) })); // data pro blender/strom.py
const side = (a, b, c) => Math.sign((b.x - a.x) * (c.y - a.y) - (b.y - a.y) * (c.x - a.x));
for (const [i, j] of E) { edges++; const a = by[i], b = by[j]; longest = Math.max(longest, Math.hypot(a.x - b.x, a.y - b.y) / UNIT); if (b.level < Math.min(...b.links.filter(l => E.some(e => e[1] === j && e[0] === l)).map(l => by[l].level))) say(`${j} má menší level než všichni rodiče`);
	for (const n of nodes) if (n !== a && n !== b) { const m = Math.min(...paths[edges - 1].slice(1).map((p, k) => dist(n, paths[edges - 1][k], p))) - n.r - 13; near = Math.min(near, m); if (m < 0) say(`větev ${i}-${j} jde přes ${n.id}`); }
	for (const [k, l] of E) if (new Set([i, j, k, l]).size === 4) { const c = by[k], d = by[l]; if (side(a, b, c) !== side(a, b, d) && side(c, d, a) !== side(c, d, b)) say(`větve ${i}-${j} a ${k}-${l} se kříží`); } }
// velká jména větví (text 340 x 104)
let title = Infinity; for (const b of arr(g(D, "BRANCH_ORDER"))) { const [x, y] = arr(g(g(g(D, "BRANCHES"), b), "title")).map(v => v * UNIT), box = [x - 170, x + 170, y - 52, y + 52]; for (const n of nodes) { title = Math.min(title, cr(n, box)); for (const q of n.boxes) title = Math.min(title, rr(q, box)); } }
if (title < 6) say("jméno větve se kryje s uzlem");
// obsah
const icons = L.run(fs.readFileSync(path.join(__dirname, "../../src/ReplicatedStorage/Ikony.luau"), "utf8").replace(/for id in (\w+):gmatch\("%S\+"\) do/g, "for _, id in slova($1) do"), "Ikony", { slova: s => { const t = new L.Tab(); s.trim().split(/\s+/).forEach((w, i) => t.m.set(i + 1, w)); return t; } }).value;
for (const n of nodes) { if (!g(icons, "MAP").m.has(n.icon)) say(`${n.id}: ikona ${n.icon} není v Ikony.MAP`); if (n.text.length > 48) say(`${n.id}: dlouhá věta`); if (n.name.length > (n.size === 1 ? 20 : 17)) say(`${n.id}: dlouhé jméno`); for (const s of n.effects.keys()) if (!g(D, "STATS").m.has(s)) say(`${n.id}: neznámá vlastnost ${s}`); }
const own = ids => L.R.tab(ids.map(i => [i, true]), []); const full = own(nodes.map(n => n.id));
const code = call(g(D, "encode"), full), back = call(g(D, "decode"), code); if (back.m.size !== nodes.length) say("encode/decode");
if (call(g(D, "fromList"), call(g(D, "toList"), full)).m.size !== nodes.length) say("toList/fromList");
// každý uzel jde koupit po sousedech
{ const have = new Set(["start"]); let go = true; while (go) { go = false; const o = own([...have]); for (const n of nodes) if (!have.has(n.id) && call(g(D, "isOpen"), o, n.raw)) { have.add(n.id); go = true; } } if (have.size !== nodes.length) say("někam se nedá dojít"); }
const total = nodes.reduce((s, n) => s + n.price, 0), used = [...new Set(nodes.map(n => n.icon))];
console.log(`Uzlů ${nodes.length} (START + ${nodes.length - 1}), větví mezi uzly ${edges}`);
for (const b of arr(g(D, "BRANCH_ORDER"))) { const l = nodes.filter(n => n.branch === b); console.log(`  ${b}: ${l.length} uzlů, ${l.reduce((s, n) => s + n.price, 0)} bodů`); }
console.log(`Nejmenší mezera mezi uzly a jmény ${least.toFixed(1)} px (${pair}), nejdál od středu ${far.toFixed(0)} px z ${PAN}, nejdelší větev ${longest.toFixed(2)} kroku, větev od cizího uzlu nejmíň ${near.toFixed(1)} px`);
console.log(`Jména větví: mezera ${title.toFixed(0)} px`);
console.log(`Cena celého stromu ${total} bodů, hráč na levelu 50 má ${START + 49} (${Math.round((START + 49) / total * 100)} %)`);
const bodyLevels = [...new Set(nodes.map(n => n.level))].sort((a, b) => a - b); console.log("Levely, na kterých se něco otevře:", bodyLevels.join(" ")); for (let l = 1; l <= 12; l++) if (!bodyLevels.includes(l)) say(`na levelu ${l} se nic neotevře`);
console.log("Otevřeno / bodů celkem:", [2, 4, 6, 8, 10, 12, 20, 30].map(l => `L${l} ${nodes.filter(n => n.level <= l).length - 1}/${START + l - 1}`).join(", "));
console.log("Ikony:", used.join(" "));
console.log(bad ? `CHYB: ${bad}` : "V POŘÁDKU, nic se nekryje.");
module.exports = { title }; process.exitCode = bad ? 1 : 0;
