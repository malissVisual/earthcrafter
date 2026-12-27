// Malý překladač Luau -> JS, jen na kontrolu souborů mimo Studio (syntaxe, neznámé globály, spuštění modulů s náhradním Robloxem).
"use strict";
const KW = new Set("and break do else elseif end false for function if in local nil not or repeat return then true until while".split(" "));
function lex(src) {
	const T = []; let i = 0, line = 1;
	const err = m => { throw Error(`řádek ${line}: ${m}`); };
	const long = () => { const m = /^\[(=*)\[/.exec(src.slice(i, i + 20)); if (!m) return null; const e = src.indexOf("]" + m[1] + "]", i); if (e < 0) err("neukončený dlouhý text"); const s = src.slice(i + m[0].length, e); i = e + m[0].length; line += s.split("\n").length - 1; return s.replace(/^\r?\n/, ""); };
	const esc = () => { const c = src[++i]; i++; const map = { n: "\n", t: "\t", r: "\r", "\\": "\\", '"': '"', "'": "'", "`": "`", "{": "{", "\n": "\n" }; if (c in map) return map[c]; if (/\d/.test(c)) { let d = c; while (d.length < 3 && /\d/.test(src[i])) d += src[i++]; return String.fromCharCode(+d); } if (c === "u") { const m = /^\{([0-9a-fA-F]+)\}/.exec(src.slice(i)); i += m[0].length; return String.fromCodePoint(parseInt(m[1], 16)); } if (c === "z") { while (/\s/.test(src[i])) i++; return ""; } err("neznámý escape \\" + c); };
	function run(stop) { // stop: "}" uvnitř interpolace
		let depth = 0;
		while (i < src.length) {
			const c = src[i];
			if (c === "\n") { line++; i++; continue; }
			if (/\s/.test(c)) { i++; continue; }
			if (src.startsWith("--", i)) { i += 2; if (src[i] === "[" && long() !== null) continue; while (i < src.length && src[i] !== "\n") i++; continue; }
			if (c === "[" && /^\[=*\[/.test(src.slice(i, i + 20))) { T.push({ t: "str", v: long(), line }); continue; }
			if (/[A-Za-z_]/.test(c)) { const m = /^[A-Za-z_]\w*/.exec(src.slice(i, i + 200))[0]; i += m.length; T.push({ t: KW.has(m) ? m : "name", v: m, line }); continue; }
			if (/\d/.test(c) || (c === "." && /\d/.test(src[i + 1]))) { const m = /^(0[xX][0-9a-fA-F_]+|0[bB][01_]+|[\d_]*\.?[\d_]*([eE][+-]?\d+)?)/.exec(src.slice(i, i + 60))[0]; i += m.length; T.push({ t: "num", v: Number(m.replace(/_/g, "")), line }); continue; }
			if (c === '"' || c === "'") { let s = ""; i++; while (src[i] !== c) { if (i >= src.length || src[i] === "\n") err("neukončený text"); s += src[i] === "\\" ? esc() : src[i++]; } i++; T.push({ t: "str", v: s, line }); continue; }
			if (c === "`") { i++; T.push({ t: "ib", line }); let s = ""; for (;;) { if (i >= src.length) err("neukončený `text`"); if (src[i] === "`") { i++; break; } if (src[i] === "\\") { s += esc(); continue; } if (src[i] === "{") { T.push({ t: "istr", v: s, line }); s = ""; i++; run("}"); T.push({ t: "iend", line }); continue; } if (src[i] === "\n") line++; s += src[i++]; } T.push({ t: "istr", v: s, line }, { t: "ie", line }); continue; }
			if (stop && c === "}" && depth === 0) { i++; return; }
			const op = ["...", "..=", "//=", "..", "==", "~=", "<=", ">=", "//", "+=", "-=", "*=", "/=", "%=", "^=", "::", "->"].find(o => src.startsWith(o, i)) || c;
			if (!"+-*/%^#=<>(){}[];:,.&|?@".includes(op[0]) && op !== "~=") err("nečekaný znak " + op);
			if (op === "{") depth++; if (op === "}") depth--;
			i += op.length; T.push({ t: op, line });
		}
		if (stop) err("neukončená interpolace");
	}
	run(); T.push({ t: "eof", line }); return T;
}
function compile(src, name = "chunk") {
	const T = lex(src); let p = 0; const globals = new Map(); let scopes = [new Map()], uid = 0, maxLocals = 0; let fn = [{ n: 0, max: 0 }];
	const pk = (o = 0) => T[p + o] || T[T.length - 1], is = t => pk().t === t;
	const fail = m => { throw Error(`${name} řádek ${pk().line}: ${m} (je tu ${pk().v ?? pk().t})`); };
	const eat = t => is(t) ? T[p++] : null, need = t => eat(t) || fail(`chybí ${t}`);
	const isW = w => is("name") && pk().v === w;
	const decl = n => { const id = `${n}_${++uid}`; scopes[scopes.length - 1].set(n, id); const f = fn[fn.length - 1]; f.n++; f.max = Math.max(f.max, f.n); return id; };
	const look = n => { for (let i = scopes.length - 1; i >= 0; i--) if (scopes[i].has(n)) return scopes[i].get(n); return null; };
	const scope = f => { scopes.push(new Map()); const before = fn[fn.length - 1].n; const r = f(); fn[fn.length - 1].n = before; scopes.pop(); return r; };
	const S = JSON.stringify;
	// typy se jen přeskočí
	function type() { eat("|"); eat("&"); for (;;) { typeAtom(); while (eat("?")); if (eat("|") || eat("&")) continue; break; } }
	function typeAtom() {
		if (isW("typeof")) { p++; need("("); expr(); need(")"); return; }
		if (is("name")) { p++; while (eat(".")) need("name"); if (is("<")) { p++; if (!is(">")) do typeList1(); while (eat(",")); need(">"); } return; }
		if (eat("nil") || eat("true") || eat("false") || eat("str")) return;
		if (eat("...")) { if (is("name") || is("{") || is("(")) typeAtom(); return; }
		if (eat("{")) { while (!is("}")) { if (eat("[")) { type(); need("]"); need(":"); type(); } else if (is("name") && pk(1).t === ":") { p += 2; type(); } else type(); if (!eat(",") && !eat(";")) break; } need("}"); return; }
		if (eat("(")) { while (!is(")")) { if (is("name") && pk(1).t === ":") p += 2; type(); if (!eat(",")) break; } need(")"); if (eat("->")) type(); return; }
		fail("čekám typ");
	}
	const typeList1 = () => type();
	const optType = () => { if (eat(":")) type(); };
	function funcBody(self) {
		if (eat("<")) { do { need("name"); eat("..."); } while (eat(",")); need(">"); }
		need("("); fn.push({ n: 0, max: 0 }); scopes.push(new Map()); const ps = []; let va = false;
		if (self) ps.push(decl("self"));
		while (!is(")")) { if (eat("...")) { va = true; optType(); break; } const n = need("name").v; optType(); ps.push(decl(n)); if (!eat(",")) break; }
		need(")"); if (eat(":")) type();
		if (va) scopes[scopes.length - 1].set("...", "va_");
		const b = block(["end"]); need("end"); scopes.pop(); const f = fn.pop(); if (f.max > 195) console.log(`POZOR ${name}: ${f.max} local ve funkci`);
		return `R.fn(function(${[...ps, ...(va ? ["...va_"] : [])].join(",")}){${b}return [];})`;
	}
	const BP = { or: [1, 2], and: [3, 4], "<": [5, 6], ">": [5, 6], "<=": [5, 6], ">=": [5, 6], "~=": [5, 6], "==": [5, 6], "..": [9, 8], "+": [10, 11], "-": [10, 11], "*": [12, 13], "/": [12, 13], "//": [12, 13], "%": [12, 13], "^": [17, 16] };
	const NM = { "<": "lt", ">": "gt", "<=": "le", ">=": "ge", "..": "cat", "+": "add", "-": "sub", "*": "mul", "/": "div", "//": "idiv", "%": "mod", "^": "pow" };
	const bin = (o, a, b) => o === "or" ? `R.or(${a},()=>${b})` : o === "and" ? `R.and(${a},()=>${b})` : o === "==" ? `R.eq(${a},${b})` : o === "~=" ? `!R.eq(${a},${b})` : `R.${NM[o]}(${a},${b})`;
	// výraz vrací { c: kód jedné hodnoty, m: kód pole hodnot (volání, ...) }
	const one = e => e.c;
	function expr(min = 0) {
		let l;
		if (eat("not")) l = { c: `!R.t(${one(expr(14))})` }; else if (eat("-")) l = { c: `R.neg(${one(expr(14))})` }; else if (eat("#")) l = { c: `R.len(${one(expr(14))})` }; else l = simple();
		for (;;) {
			if (eat("::")) { type(); l = { c: l.c }; continue; }
			const b = BP[pk().t]; if (!b || b[0] < min) break; const o = T[p++].t; const r = expr(b[1]); l = { c: bin(o, one(l), one(r)) };
		}
		return l;
	}
	function simple() {
		const k = pk();
		if (eat("num")) return { c: String(k.v) }; if (eat("str")) return suffix({ c: S(k.v) }, false);
		if (eat("nil")) return { c: "undefined" }; if (eat("true")) return { c: "true" }; if (eat("false")) return { c: "false" };
		if (eat("...")) { if (!look("...")) fail("... mimo funkci"); return { c: "va_[0]", m: "va_" }; }
		if (eat("function")) return { c: funcBody() };
		if (eat("ib")) { const s = []; while (!is("ie")) { if (is("istr")) s.push(S(T[p++].v)); else { s.push(`R.str(${one(expr())})`); need("iend"); } } p++; return { c: `(${s.join("+")})` }; }
		if (eat("if")) { const a = one(expr()); need("then"); const b = one(expr()); let c; if (is("elseif")) { pk().t = "if"; c = one(simple()); } else { need("else"); c = one(expr()); } return { c: `(R.t(${a})?${b}:${c})` }; }
		if (is("{")) return { c: table() };
		return suffix(prim(), true);
	}
	function prim() { if (eat("(")) { const e = expr(); need(")"); return { c: `(${e.c})` }; } const n = need("name"); const id = look(n.v); if (id) return { c: id, l: id }; if (!globals.has(n.v)) globals.set(n.v, n.line); return { c: `G.${n.v}`, l: `G.${n.v}` }; }
	function suffix(e, all) {
		for (;;) {
			if (eat(".")) { const n = need("name").v; e = { c: `R.get(${e.c},${S(n)})`, o: e.c, k: S(n) }; }
			else if (all && eat("[")) { const k = one(expr()); need("]"); e = { c: `R.get(${e.c},${k})`, o: e.c, k }; }
			else if (is(":") && pk(1).t === "name" && ["(", "str", "{"].includes(pk(2).t)) { p++; const n = need("name").v; const a = args(); e = call(`R.met(${e.c},${S(n)},${a})`); }
			else if (all && (is("(") || is("str") || is("{"))) { const a = args(); e = call(`R.call(${e.c},${a},${pk().line})`); }
			else return e;
		}
	}
	const call = m => ({ c: `${m}[0]`, m, isCall: true });
	function list(xs) { if (!xs.length) return "[]"; const l = xs[xs.length - 1]; const h = xs.slice(0, -1).map(one); return l.m ? (h.length ? `[${h.join(",")},...${l.m}]` : l.m) : `[${[...h, one(l)].join(",")}]`; }
	function args() { if (is("str")) return `[${S(T[p++].v)}]`; if (is("{")) return `[${table()}]`; need("("); const xs = is(")") ? [] : exprs(); need(")"); return list(xs); }
	function exprs() { const r = [expr()]; while (eat(",")) r.push(expr()); return r; }
	function table() { need("{"); const items = []; const arr = []; while (!is("}")) { if (eat("[")) { const k = one(expr()); need("]"); need("="); items.push(`[${k},${one(expr())}]`); } else if (is("name") && pk(1).t === "=") { const k = T[p].v; p += 2; items.push(`[${S(k)},${one(expr())}]`); } else arr.push(expr()); if (!eat(",") && !eat(";")) break; } need("}"); return `R.tab([${items.join(",")}],${list(arr)})`; }
	const put = (e, v) => e.l ? `${e.l}=${v};` : e.o ? `R.set(${e.o},${e.k},${v});` : fail("sem se nedá přiřadit");
	function block(ends) { let out = ""; while (!ends.includes(pk().t)) { if (is("eof")) fail("chybí end"); if (is("return")) { p++; const xs = ends.includes(pk().t) || is(";") || is("eof") ? [] : exprs(); eat(";"); out += `return ${list(xs)};`; if (!ends.includes(pk().t) && !is("eof")) fail("kód za return"); break; } out += stat(); eat(";"); } return out; }
	function stat() {
		if (eat("local")) {
			if (eat("function")) { const n = need("name").v; const id = decl(n); return `let ${id};${id}=${funcBody()};`; }
			const ns = []; do { const n = need("name").v; optType(); ns.push(n); } while (eat(",")); const xs = eat("=") ? exprs() : []; const l = list(xs); const ids = ns.map(decl);
			return ids.length === 1 && xs.length === 1 ? `let ${ids[0]}=${one(xs[0])};` : `let [${ids.join(",")}]=${l};`;
		}
		if (is("name") && (pk().v === "type" || pk().v === "export") && pk(1).t === "name") { if (isW("export")) p++; p++; need("name"); if (eat("<")) { do need("name"); while (eat(",")); need(">"); } need("="); type(); return ""; }
		if (isW("continue") && !["=", ".", "(", "[", ":", ",", "+="].includes(pk(1).t)) { p++; return "continue;"; }
		if (eat("break")) return "break;";
		if (eat("do")) { const b = scope(() => block(["end"])); need("end"); return `{${b}}`; }
		if (eat("while")) { const c = one(expr()); need("do"); const b = scope(() => block(["end"])); need("end"); return `while(R.t(${c})){${b}}`; }
		if (eat("repeat")) return scope(() => { const b = block(["until"]); need("until"); const c = one(expr()); return `for(;;){${b} if(R.t(${c}))break;}`; });
		if (eat("if")) { const c = one(expr()); need("then"); let s = `if(R.t(${c})){${scope(() => block(["end", "else", "elseif"]))}}`; for (;;) { if (eat("elseif")) { const d = one(expr()); need("then"); s += `else if(R.t(${d})){${scope(() => block(["end", "else", "elseif"]))}}`; } else if (eat("else")) { s += `else{${scope(() => block(["end"]))}}`; need("end"); break; } else { need("end"); break; } } return s; }
		if (eat("for")) {
			const ns = []; do { const n = need("name").v; optType(); ns.push(n); } while (eat(","));
			if (eat("=")) { const xs = exprs(); need("do"); return scope(() => { const id = decl(ns[0]); const b = block(["end"]); need("end"); return `for(const ${id}_c of R.range(${xs.map(one).join(",")})){let ${id}=${id}_c;${b}}`; }); }
			need("in"); const l = list(exprs()); need("do"); return scope(() => { const ids = ns.map(decl); const b = block(["end"]); need("end"); return `for(let [${ids.join(",")}] of R.iter(${l})){${b}}`; });
		}
		if (eat("function")) { const n = need("name").v; const id = look(n); let e = { c: id || `G.${n}`, l: id || `G.${n}` }; let self = false; while (is(".") || is(":")) { self = T[p++].t === ":"; const k = S(need("name").v); e = { c: `R.get(${e.c},${k})`, o: e.c, k }; } return put(e, funcBody(self)); }
		const e = suffix(prim(), true);
		if (is("=") || is(",")) { const ts = [e]; while (eat(",")) ts.push(suffix(prim(), true)); need("="); const xs = exprs(); if (ts.length === 1 && xs.length === 1) return put(e, one(xs[0])); const v = `v_${++uid}`; return `{const ${v}=${list(xs)};${ts.map((t, i) => put(t, `${v}[${i}]`)).join("")}}`; }
		const o = pk().t; if (o.length > 1 && o.endsWith("=") && NM[o.slice(0, -1)]) { p++; return put(e, bin(o.slice(0, -1), e.c, one(expr()))); }
		if (!e.isCall) fail("neúplný příkaz"); return e.m + ";";
	}
	const body = block(["eof"]);
	return { js: `"use strict";${body}return [];`, globals, topLocals: fn[0].max };
}
// Běh --------------------------------------------------------------------------------
class Tab { constructor() { this.m = new Map(); } }
const R = {
	Tab, t: v => v !== undefined && v !== null && v !== false, fn: f => f,
	or: (a, b) => R.t(a) ? a : b(), and: (a, b) => R.t(a) ? b() : a,
	eq: (a, b) => a === b || (a == null && b == null) || (a && a.eq && b && b.eq ? a.eq(b) : false),
	num(a, w) { if (typeof a !== "number") throw Error(`${w}: ${R.type(a)} není číslo`); return a; },
	type: v => v == null ? "nil" : v instanceof Tab ? "table" : typeof v === "object" ? (v.type || "userdata") : typeof v,
	str: v => v == null ? "nil" : typeof v === "number" ? (Number.isInteger(v) ? String(v) : String(+v.toPrecision(14))) : v instanceof Tab ? "table" : String(v),
	tab(kv, arr) { const t = new Tab(); arr.forEach((v, i) => { if (v != null) t.m.set(i + 1, v); }); for (const [k, v] of kv) if (v != null) t.m.set(k, v); return t; },
	get(o, k) { if (o == null) throw Error(`čtu "${R.str(k)}" z nil`); if (o instanceof Tab) return o.m.get(k); if (typeof o === "string") return G.string.m.get(k); if (o.get) return o.get(k); throw Error(`čtu "${R.str(k)}" z ${R.type(o)}`); },
	set(o, k, v) { if (o == null) throw Error(`zapisuju "${R.str(k)}" do nil`); if (o instanceof Tab) { if (k == null) throw Error("klíč je nil"); if (v == null) o.m.delete(k); else o.m.set(k, v); } else if (o.set) o.set(k, v); else throw Error(`zapisuju do ${R.type(o)}`); },
	call(f, a, line) { if (typeof f !== "function") throw Error(`volám ${R.type(f)} (řádek asi ${line})`); const r = f(...a); return Array.isArray(r) ? r : r === undefined ? [] : [r]; },
	met(o, n, a) { const f = R.get(o, n); if (typeof f !== "function") throw Error(`metoda ${n} chybí`); const r = f(o, ...a); return Array.isArray(r) ? r : r === undefined ? [] : [r]; },
	len(o) { if (typeof o === "string") return Buffer.byteLength(o); let n = 0; while (o.m.has(n + 1)) n++; return n; },
	*range(a, b, s = 1) { for (let i = R.num(a, "for"); s > 0 ? i <= R.num(b, "for") : i >= b; i += s) yield i; },
	*iter([f, s, c]) { if (f instanceof Tab) { const n = R.len(f); for (let i = 1; i <= n; i++) if (f.m.has(i)) yield [i, f.m.get(i)]; for (const k of [...f.m.keys()]) if (!(Number.isInteger(k) && k >= 1 && k <= n) && f.m.has(k)) yield [k, f.m.get(k)]; return; } if (typeof f !== "function") throw Error("procházím " + R.type(f)); for (;;) { const r = f(s, c); if (r[0] == null) return; c = r[0]; yield r; } },
	neg: a => a.neg ? a.neg() : -R.num(a, "-"), cat: (a, b) => R.str(a) + R.str(b),
};
const ops = { add: (a, b) => a + b, sub: (a, b) => a - b, mul: (a, b) => a * b, div: (a, b) => a / b, idiv: (a, b) => Math.floor(a / b), mod: (a, b) => a - Math.floor(a / b) * b, pow: (a, b) => a ** b, lt: (a, b) => a < b, gt: (a, b) => a > b, le: (a, b) => a <= b, ge: (a, b) => a >= b };
for (const [n, f] of Object.entries(ops)) R[n] = (a, b) => { if (a && a.op) return a.op(n, b); if (b && b.op) return b.op(n, a, true); if (typeof a === "string" && typeof b === "string" && n.length === 2) return f(a, b); return f(R.num(a, n), R.num(b, n)); };
const lib = o => { const t = new Tab(); for (const k in o) t.m.set(k, o[k]); return t; };
class V2 { constructor(x, y) { this.x = x; this.y = y; this.type = "Vector2"; } get(k) { return { X: this.x, Y: this.y, Magnitude: Math.hypot(this.x, this.y) }[k]; } op(n, b) { return n === "mul" ? new V2(this.x * b, this.y * b) : n === "add" ? new V2(this.x + b.x, this.y + b.y) : new V2(this.x - b.x, this.y - b.y); } }
const fmt = (f, ...a) => f.replace(/%(\.(\d+))?([dfxs%])/g, (_, __, d, c) => c === "%" ? "%" : c === "f" ? R.num(a.shift(), "format").toFixed(d ?? 6) : c === "x" ? a.shift().toString(16) : R.str(a.shift()));
const G = {
	math: lib({ floor: Math.floor, ceil: Math.ceil, round: x => Math.sign(x) * Math.floor(Math.abs(x) + 0.5), max: Math.max, min: Math.min, abs: Math.abs, sqrt: Math.sqrt, sin: Math.sin, cos: Math.cos, rad: x => x * Math.PI / 180, clamp: (x, a, b) => Math.min(b, Math.max(a, x)), huge: Infinity, pi: Math.PI }),
	table: lib({ insert: (t, a, b) => { if (b === undefined) t.m.set(R.len(t) + 1, a); else { for (let i = R.len(t); i >= a; i--) t.m.set(i + 1, t.m.get(i)); t.m.set(a, b); } }, concat: (t, s = "") => { const r = []; for (let i = 1; i <= R.len(t); i++) r.push(R.str(t.m.get(i))); return r.join(s); }, sort: t => { const a = []; for (let i = 1; i <= R.len(t); i++) a.push(t.m.get(i)); a.sort((x, y) => x - y).forEach((v, i) => t.m.set(i + 1, v)); }, clear: t => t.m.clear(), clone: t => { const n = new Tab(); n.m = new Map(t.m); return n; } }),
	string: lib({ format: fmt, sub: (s, a, b = -1) => s.slice(a > 0 ? a - 1 : s.length + a, b < 0 ? s.length + b + 1 : b) }),
	bit32: lib({ extract: (n, i) => (n >>> i) & 1 }),
	Vector2: lib({ new: (x = 0, y = 0) => new V2(x, y) }), Color3: lib({ fromRGB: (r, g, b) => lib({ R: r, G: g, B: b }), new: () => lib({}) }),
	tostring: v => R.str(v), tonumber: (v, b) => { const n = b ? parseInt(v, b) : Number(v); return Number.isNaN(n) ? undefined : n; }, typeof: v => R.type(v), type: v => R.type(v),
};
const run = (src, name, env = {}) => { const c = compile(src, name); const g = Object.assign(Object.create(G), env); return { value: new Function("R", "G", c.js)(R, g)[0], ...c }; };
module.exports = { compile, run, R, G, Tab, V2, lib };
