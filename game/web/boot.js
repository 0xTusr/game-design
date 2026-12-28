// Starts the browser game, and keeps it smooth. Everything here is about waiting less:
//   Rhythm    pictures come at an even beat of the screen, never above 120 a second
//   Workshop  the graphics card's programs (shaders) are built side by side while the files come in, not one by one in the middle of a game
//   Files     the engine, the game and the films keep their name until they change, so a browser downloads them once
// Why and how it was measured: docs/knowledge/web-performance.md. The page around it: shell.html. Names and sizes (FILES): web/pack.mjs.
"use strict";

// ---- Rhythm ----------------------------------------------------------------------------------------------------------------
// The engine's own cap lets a picture go by whenever its clock and the screen's differ by a hair, and that looks like stutter. So
// the page counts the beats of the screen: every one at 60 Hz, every second one at 120 or 144 Hz, every third one at 240 Hz.
//
// A browser (almost) stops calling a page that is not on screen, also behind another window. When you host a room and look at your
// chat for a moment, the game would stop for everybody. So while playing online (the game sets partyOnline), a small timer keeps it
// going at a calm pace. Playing alone it simply pauses.
const rhythm = window.partyRhythm = { most: 84, /* a phone: 60, it has no fan */ rate: 60, every: 1, work: 0 }; // most: the game sets it (Perf), 84 or 120
(() => {
	const real = window.requestAnimationFrame.bind(window);
	const waiting = new Map();
	const steps = [];
	let next = 1, asked = false, beats = 0, last = 0, drawn = 0;
	const ask = () => { if (!asked) { asked = true; real(beat); } };
	const run = (now) => {
		const from = performance.now();
		const tasks = [...waiting.values()];
		waiting.clear();
		for (const task of tasks) task(now);
		rhythm.work += (performance.now() - from - rhythm.work) * 0.05;
	};
	function beat(now) {
		asked = false;
		drawn = performance.now();
		if (last && now - last > 2) steps.push(now - last);
		last = now;
		if (steps.length >= 60) { // the quicker ones tell how fast the screen is; the slow ones are pictures that came late
			rhythm.rate = 1000 / steps.sort((a, b) => a - b)[12];
			steps.length = 0;
			rhythm.every = Math.max(1, Math.ceil(rhythm.rate / (Math.min(rhythm.most, window.partyPhone ? 60 : 120) * 1.03)));
		}
		if (++beats % rhythm.every) return ask();
		run(now);
	}
	window.partyOnline = false;
	window.partyAway = () => performance.now() - drawn > 500; // nobody sees the page, the small timer keeps us going (NetStats tells the others)
	window.requestAnimationFrame = (task) => { waiting.set(next, task); ask(); return next++; };
	window.cancelAnimationFrame = (id) => waiting.delete(id);
	const clock = new Worker(URL.createObjectURL(new Blob(["setInterval(() => postMessage(0), 33)"], { type: "text/javascript" })));
	clock.onmessage = () => { if (window.partyOnline && waiting.size && performance.now() - drawn > 100) run(performance.now()); };
})();

// ---- Workshop --------------------------------------------------------------------------------------------------------------
// The engine builds a shader the moment something needs it, and waits for each one: 25 seconds on a first visit, and hitches in every
// game. We know them all beforehand (web/shaders.json.br, made by `sh tools/web.sh shaders`), so we build them early, several at a time,
// and hand the finished one over when the engine asks for exactly the same. What we do not have is built the old way.
//
// Of every four heavy programs the engine asks for, three are never used to draw anything. So a program that is not ready is first only
// "paper": the page answers the engine's questions about it from the list, and builds it when the engine really wants to draw with it.
const SCISSOR_TEST = 0xc11, COMPILE_STATUS = 0x8b81, LINK_STATUS = 0x8b82, ACTIVE_UNIFORMS = 0x8b86, ACTIVE_BLOCKS = 0x8a36, COMPLETION_STATUS = 0x91b1, VERTEX = 0x8b31, FRAGMENT = 0x8b30;
const CORES = navigator.hardwareConcurrency || 4;
const MANY = Math.max(2, Math.min(8, CORES >> 1)), FEW = 2; // at once: while waiting, while playing

function fingerprint(text) { // cyrb53, public domain
	let a = 0xdeadbeef, b = 0x41c6ce57;
	for (let i = 0; i < text.length; i++) {
		const c = text.charCodeAt(i);
		a = Math.imul(a ^ c, 2654435761);
		b = Math.imul(b ^ c, 1597334677);
	}
	a = Math.imul(a ^ (a >>> 16), 2246822507) ^ Math.imul(b ^ (b >>> 13), 3266489909);
	b = Math.imul(b ^ (b >>> 16), 2246822507) ^ Math.imul(a ^ (a >>> 13), 3266489909);
	return `${text.length}.${(4294967296 * (2097151 & b) + (a >>> 0)).toString(36)}`;
}

class Workshop {
	constructor(gl) {
		this.gl = gl;
		this.raw = WebGL2RenderingContext.prototype;
		// The engine switches these on as well; the same ones have to be on for a program to come out the same.
		for (const name of gl.getSupportedExtensions() || []) if (!/lose_context|debug/.test(name)) gl.getExtension(name);
		this.sideBySide = !!gl.getExtension("KHR_parallel_shader_compile");
		this.known = new Map(); // fingerprint -> job
		this.shaders = new Map(); // halves of programs
		this.queue = [];
		this.busy = [];
		this.most = MANY;
		this.count = { known: 0, built: 0, used: 0, missed: 0, late: 0, twice: 0, paper: 0 };
		this.missed = [];
		this.#takeOver();
	}

	/** list: see web/shaders.mjs. */
	learn(list) {
		this.list = list;
		for (const [vertex, fragment, places, outputs, scene, facts] of list.programs) {
			const job = { facts: list.facts[facts], vertex, fragment, places: list.places[places], outputs: list.outputs[outputs], scenes: window.partyLazy ? [] : list.scenes[scene], state: "waiting", spare: [] };
			job.key = `${list.keys[vertex]} ${list.keys[fragment]} ${JSON.stringify(job.places)} ${JSON.stringify(job.outputs)}`;
			this.known.set(job.key, job);
			if (job.scenes.length) this.queue.push(job); // the others were never drawn with
		}
		this.count.known = this.queue.length;
		this.first("menu");
		this.timer = setInterval(() => this.#work(), 8);
	}

	/** These come first now: the scene that is about to open. */
	first(scene) {
		this.wanted = scene;
		const [mine, others] = [[], []];
		for (const job of this.queue) (job.scenes.includes(scene) ? mine : others).push(job);
		this.queue = mine.concat(others);
	}

	/** How much of what a scene needs is ready, 0 to 1. */
	ready(scene) {
		const jobs = [...this.known.values()].filter((job) => job.scenes.includes(scene));
		return jobs.length ? jobs.filter((job) => job.state === "ready").length / jobs.length : 1;
	}

	/** The engine wants to draw with a program that was only paper until now. */
	#realize(program) {
		const { gl, raw } = this, { sets, binds } = program.paper, job = program.job;
		program.paper = null;
		if (job.spare.length) { program.real = job.spare.pop(); this.count.used++; }
		else if (job.state === "building") { program.real = job.program; job.state = "ready"; this.count.late++; }
		else {
			this.queue = this.queue.filter((other) => other !== job);
			this.#build(program);
			this.count[job.state === "ready" ? "twice" : "late"]++; // twice: two toys wear the same one at the same time
			job.state = "ready";
		}
		const real = program.real || program;
		if (!raw.getProgramParameter.call(gl, real, LINK_STATUS)) console.error("A shader did not build:", job.key, raw.getProgramInfoLog.call(gl, real));
		raw.useProgram.call(gl, real);
		for (const [place, [name, values]] of sets) raw[name].call(gl, this.#place(place), ...values);
		for (const [index, binding] of binds) raw.uniformBlockBinding.call(gl, real, index, binding);
	}

	#place(paper) { return (paper.real ??= this.raw.getUniformLocation.call(this.gl, paper.program.real || paper.program, paper.name)); }

	/** Builds it here and now, the way the engine meant it. */
	#build(program) {
		const { gl, raw } = this;
		// Our own copies of the two halves: the engine has thrown its own away by the time a paper program is built.
		for (const [type, text] of [[VERTEX, program.job?.vertex ?? program.texts[0]], [FRAGMENT, program.job?.fragment ?? program.texts[1]]]) raw.attachShader.call(gl, program, this.#shader(type, text));
		for (const [index, name] of program.places || []) raw.bindAttribLocation.call(gl, program, index, name);
		if (program.outputs) raw.transformFeedbackVaryings.call(gl, program, program.outputs[0], program.outputs[1]);
		raw.linkProgram.call(gl, program);
	}

	idle() { return !this.busy.length && !(this.sideBySide && this.queue.length); }

	#work() {
		const { gl, raw } = this;
		if (gl.isContextLost()) return clearInterval(this.timer);
		// Firefox cannot tell whether one is done, only wait for it. So there: one a turn, and only what somebody is waiting for.
		this.busy = this.busy.filter((job, place) => {
			if (this.sideBySide ? !raw.getProgramParameter.call(gl, job.program, COMPLETION_STATUS) : place > 0) return true;
			if (job.state === "building") {
				if (raw.getProgramParameter.call(gl, job.program, LINK_STATUS)) { job.state = "ready"; job.spare.push(job.program); this.count.built++; }
				else { raw.deleteProgram.call(gl, job.program); this.known.delete(job.key); }
			}
			return false;
		});
		for (let started = 0; started < 2 && this.busy.length < this.most && this.queue.length; started++) {
			if (!this.sideBySide && !this.queue[0].scenes.includes(this.wanted)) break;
			this.#start(this.queue.shift());
		}
	}

	#start(job) {
		const { gl, raw } = this;
		job.program = raw.createProgram.call(gl);
		for (const [type, text] of [[VERTEX, job.vertex], [FRAGMENT, job.fragment]]) raw.attachShader.call(gl, job.program, this.#shader(type, text));
		for (const [index, name] of job.places) raw.bindAttribLocation.call(gl, job.program, index, name);
		if (job.outputs) raw.transformFeedbackVaryings.call(gl, job.program, job.outputs[0], job.outputs[1]);
		raw.linkProgram.call(gl, job.program);
		job.state = "building";
		this.busy.push(job);
	}

	/** Many programs share a half, so each half is made once. text: its number in the list, or the text itself. */
	#shader(type, text) {
		const { gl, raw, list } = this;
		if (this.shaders.has(text)) return this.shaders.get(text);
		let source = text;
		if (typeof text === "number") {
			const parts = [], pieces = list.texts[text];
			for (let i = 0; i < pieces.length; i += 2) for (let n = 0; n < pieces[i + 1]; n++) parts.push(list.lines[pieces[i] + n]);
			source = parts.join("\n");
		}
		const shader = raw.createShader.call(gl, type);
		raw.shaderSource.call(gl, shader, source);
		raw.compileShader.call(gl, shader);
		this.shaders.set(text, shader);
		return shader;
	}

	#takeOver() {
		const { gl, raw } = this, shop = this;
		// The engine asks this once a picture. The card answers only after it has caught up with everything, and all that time the game
		// stood still: 15 of its 25 milliseconds. We know the answer, because we see it being switched.
		let scissor = false;
		gl.enable = (what) => { if (what === SCISSOR_TEST) scissor = true; raw.enable.call(gl, what); };
		gl.disable = (what) => { if (what === SCISSOR_TEST) scissor = false; raw.disable.call(gl, what); };
		gl.getParameter = (what) => (what === SCISSOR_TEST ? scissor : raw.getParameter.call(gl, what));

		// The same with "is this frame buffer complete?", once a picture, 4 milliseconds. The answer only changes with what hangs on it.
		const FRAMEBUFFER = 0x8d40, READ = 0x8ca8;
		let complete = new WeakMap(), drawInto = null, readFrom = null;
		gl.bindFramebuffer = (target, buffer) => {
			if (target !== READ) drawInto = buffer;
			if (target === READ || target === FRAMEBUFFER) readFrom = buffer;
			raw.bindFramebuffer.call(gl, target, buffer);
		};
		gl.checkFramebufferStatus = (target) => {
			const buffer = target === READ ? readFrom : drawInto;
			if (!buffer) return raw.checkFramebufferStatus.call(gl, target);
			if (!complete.has(buffer)) complete.set(buffer, raw.checkFramebufferStatus.call(gl, target));
			return complete.get(buffer);
		};
		for (const name of ["framebufferTexture2D", "framebufferTextureLayer", "framebufferRenderbuffer", "renderbufferStorage", "renderbufferStorageMultisample",
			"texStorage2D", "texStorage3D", "deleteTexture", "deleteRenderbuffer", "deleteFramebuffer"]) {
			gl[name] = (...a) => {
				complete = new WeakMap();
				if (name === "deleteFramebuffer") { if (a[0] === drawInto) drawInto = null; if (a[0] === readFrom) readFrom = null; }
				return raw[name].apply(gl, a);
			};
		}
		for (const name of ["texImage2D", "texImage3D"]) gl[name] = (...a) => {
			if (!a.some((part) => part && typeof part === "object")) complete = new WeakMap(); // empty: something to draw into
			return raw[name].apply(gl, a);
		};

		// A shader is only really made once we know that its program is not there yet.
		gl.createShader = (type) => { const shader = raw.createShader.call(gl, type); shader.type = type; return shader; };
		gl.shaderSource = (shader, text) => { shader.text = text; };
		gl.getShaderSource = (shader) => shader.text;
		gl.compileShader = () => {};
		gl.getShaderParameter = (shader, what) => (what === COMPILE_STATUS ? true : raw.getShaderParameter.call(gl, shader, what));
		gl.attachShader = (program, shader) => { (program.halves ||= []).push(shader); };
		gl.detachShader = () => {};
		gl.bindAttribLocation = (program, index, name) => { (program.places ||= []).push([index, name]); };
		gl.transformFeedbackVaryings = (program, names, mode) => { program.outputs = [[...names], mode]; };
		gl.linkProgram = (program) => {
			const halves = [VERTEX, FRAGMENT].map((type) => program.halves.find((shader) => shader.type === type));
			const [vertex, fragment] = halves.map((shader) => shader.text), places = program.places || [], outputs = program.outputs || null;
			const key = `${fingerprint(vertex)} ${fingerprint(fragment)} ${JSON.stringify(places)} ${JSON.stringify(outputs)}`;
			let job = shop.known.get(key);
			if (job?.spare.length) {
				shop.count.used++;
				program.job = job;
				program.real = job.spare.pop();
				return;
			}
			program.texts = [vertex, fragment];
			program.halves = null;
			if (job?.facts) {
				shop.count.paper++;
				program.job = job;
				program.paper = { sets: new Map(), binds: [] };
				return;
			}
			shop.#build(program);
			if (window.partyRecord) shop.#record(program, { vertex, fragment, places, outputs, scenes: {} });
			if (job) shop.count.twice++;
			else {
				job = { key, scenes: [], spare: [] };
				shop.known.set(key, job);
				shop.count.missed++;
				shop.missed.push(`${window.party?.scene || ""}: ${/#define MODE_\w+|#define USE_\w+/.exec(fragment)?.[0] || ""} ${fragment.length}`);
			}
			job.state = "ready";
			program.job = job;
		};
		// The engine throws a program away with the last toy that wore it, and wants it back in the next game. So it goes on the shelf.
		gl.deleteProgram = (program) => {
			if (!program) return;
			if (program.job && !program.paper) program.job.spare.push(program.real || program);
			else raw.deleteProgram.call(gl, program);
			if (program.real) raw.deleteProgram.call(gl, program); // only the empty shell
			program.job = null;
		};
		gl.useProgram = (program) => {
			this.current = program;
			raw.useProgram.call(gl, program && !program.paper ? program.real || program : null);
		};
		// Only drawing needs the real one. At its start the engine sets up a dozen effects that nothing uses yet; waiting for those was half of
		// the time in which the page did not react.
		for (const name of ["drawArrays", "drawElements", "drawArraysInstanced", "drawElementsInstanced", "drawRangeElements", "beginTransformFeedback"]) {
			const plain = raw[name];
			gl[name] = (a, b, c, d, e, f) => {
				const program = this.current;
				if (program?.paper) shop.#realize(program);
				if (program?.record) program.record.scenes[window.party?.scene || "?"] = 1;
				plain.call(gl, a, b, c, d, e, f);
			};
		}
		// Questions about a program. On paper we know the answers of those the engine asks right after building.
		for (const name of ["getProgramParameter", "getProgramInfoLog", "getUniformLocation", "getAttribLocation", "getActiveUniform", "getActiveAttrib", "getActiveUniforms",
			"getUniformIndices", "getUniformBlockIndex", "uniformBlockBinding", "getActiveUniformBlockParameter", "getActiveUniformBlockName", "getFragDataLocation", "validateProgram", "getTransformFeedbackVarying"]) {
			const plain = raw[name];
			gl[name] = (program, ...rest) => {
				if (program.paper) {
					const answer = shop.#answer(program, name, rest);
					if (answer !== undefined) return answer;
					shop.#realize(program);
					raw.useProgram.call(gl, this.current && !this.current.paper ? this.current.real || this.current : null);
				}
				return plain.call(gl, program.real || program, ...rest);
			};
		}
		for (const name of Object.getOwnPropertyNames(raw).filter((name) => /^uniform(\d|Matrix)/.test(name))) {
			const plain = raw[name];
			gl[name] = (place, ...values) => {
				if (!place?.program) return plain.call(gl, place, ...values);
				if (place.program.paper) {
					// The engine points into its whole memory: (..., memory, from, how many). Only that little piece is for us to keep.
					const at = values.findIndex((v) => ArrayBuffer.isView(v)), from = values[at + 1] || 0;
					if (at >= 0) values.splice(at, 3, values[at].slice(from, values[at + 2] ? from + values[at + 2] : undefined));
					const { sets } = place.program.paper;
					sets.delete(place); // the last value counts, in the order they came
					return void sets.set(place, [name, values]);
				}
				return plain.call(gl, shop.#place(place), ...values);
			};
		}
	}

	#answer(program, question, [what, more]) {
		const { uniforms, blocks } = program.job.facts;
		if (question === "getProgramParameter") return what === LINK_STATUS ? true : what === ACTIVE_UNIFORMS ? uniforms.length : undefined;
		if (question === "getActiveUniform") return { name: uniforms[what][0], size: uniforms[what][1], type: uniforms[what][2] };
		if (question === "getUniformLocation") return { program, name: what };
		if (question === "getUniformBlockIndex") return blocks.includes(what) ? blocks.indexOf(what) : 0xffffffff;
		if (question === "uniformBlockBinding") { program.paper.binds.push([what, more]); return null; }
	}

	/** For web/shaders.mjs: what this program is, and in which scenes something was drawn with it. */
	#record(program, entry) {
		const { gl, raw } = this, count = (what) => raw.getProgramParameter.call(gl, program, what);
		entry.facts = {
			uniforms: Array.from({ length: count(ACTIVE_UNIFORMS) }, (_, i) => raw.getActiveUniform.call(gl, program, i)).map((u) => [u.name, u.size, u.type]),
			blocks: Array.from({ length: count(ACTIVE_BLOCKS) }, (_, i) => raw.getActiveUniformBlockName.call(gl, program, i)),
		};
		window.partyRecord.push(program.record = entry);
	}
}

// ---- Page ------------------------------------------------------------------------------------------------------------------
const element = (id) => document.getElementById(id);
const canvas = element("canvas"), wait = element("wait"), note = element("note"), bar = element("bar"), soon = element("soon");
const COLORS = ["#8d6cc8", "#e79f63", "#ffcc45", "#8fbc92", "#92acd9", "#e26d5f"];
for (let i = 0; i < 12; i++) bar.append(Object.assign(document.createElement("i"), { style: `--c:${COLORS[i % 6]}` }));
const HERE = ["localhost", "127.0.0.1"].includes(location.hostname);

function problem(text) {
	wait.hidden = false;
	wait.className = "problem";
	note.textContent = text;
}

// Testing on your own PC: /play/?args=--local,--bots=3
const asked = HERE && new URLSearchParams(location.search).get("args");
if (asked) CONFIG.args = ["--", ...asked.split(",")];

// A phone or a tablet: only thumbs. The game shows its buttons at once (scripts/touch.gd) and starts with a lighter picture (web_pace.gd).
window.partyPhone = matchMedia("(pointer: coarse)").matches && !matchMedia("(any-pointer: fine)").matches;
document.documentElement.classList.toggle("phone", window.partyPhone);
// The picture goes to the very edge of the screen, also beside the camera hole. The game asks how much of the left and right side that hole takes.
window.partyEdges = () => {
	const inside = getComputedStyle(document.getElementById("edges"));
	return [inside.paddingLeft, inside.paddingRight].map((side) => (parseFloat(side) / innerWidth || 0).toFixed(4)).join(",");
};

// ---- Sound -----------------------------------------------------------------------------------------------------------------
// The browser plays each sound as one Web Audio source. Two things are ours to put right (docs/knowledge/sound.md):
// the engine starts a loop again only after it ended, a small gap every time round, so the music and the room (the only sounds this long)
// loop in the browser itself; and before the first click or key everything waits, and would all come out at once, so short sounds are dropped.
const startSound = window.AudioBufferSourceNode?.prototype.start;
if (startSound) AudioBufferSourceNode.prototype.start = function (...how) {
	const long = this.buffer?.duration > 15;
	if (long) this.loop = true;
	startSound.apply(this, how);
	if (!long && this.context.state !== "running" && navigator.userActivation?.hasBeenActive === false) this.stop();
};

// Keys belong to the game, also after a click next to it.
addEventListener("pointerdown", () => canvas.focus());
addEventListener("contextmenu", (event) => event.preventDefault());
// The game starts in fullscreen. A browser allows that only during a click or a key, so the first one does it, also while loading (a controller
// does not count for a browser). Once: whoever leaves it, wants to. Switched off in the settings (or F11): remembered for the next visit.
// The whole page goes, not only the canvas, or the words on top of the game would be gone.
const root = document.documentElement, fill = root.requestFullscreen || root.webkitRequestFullscreen;
const wish = { get: () => { try { return localStorage.getItem("party-screen"); } catch { return null; } }, set: (what) => { try { localStorage.setItem("party-screen", what); } catch {} } };
const isFull = () => !!(document.fullscreenElement || document.webkitFullscreenElement);
// The engine only calls it full, and only listens, when it is the canvas itself.
for (const name of ["fullscreenElement", "webkitFullscreenElement"]) {
	const real = Object.getOwnPropertyDescriptor(Document.prototype, name)?.get;
	if (real) Object.defineProperty(document, name, { get: () => (real.call(document) ? canvas : null) });
}
for (const kind of ["fullscreenchange", "webkitfullscreenchange"]) document.addEventListener(kind, (event) => {
	if (event.target !== canvas) canvas.dispatchEvent(new Event(kind, { bubbles: true }));
});
if (fill) {
	const leave = (document.exitFullscreen || document.webkitExitFullscreen).bind(document);
	canvas.requestFullscreen = () => { wish.set("full"); return fill.call(root); }; // these two are what the game's own setting calls
	document.exitFullscreen = () => { wish.set("window"); return leave(); };
	const first = (event) => {
		if (event.type === "keydown" && (event.key.length > 1 && event.key !== "Enter" || event.ctrlKey || event.metaKey || event.altKey) || event.target.closest?.("a")) return;
		for (const kind of ["pointerup", "keydown"]) removeEventListener(kind, first, true);
		element("full").hidden = true;
		if (!isFull()) Promise.resolve(fill.call(root)).then(() => window.partyPhone && screen.orientation?.lock?.("landscape")).catch(() => {}); // iPhones do neither
	};
	if (wish.get() !== "window") {
		element("full").hidden = false;
		for (const kind of ["pointerup", "keydown"]) addEventListener(kind, first, true);
	}
}
// Fullscreen: Esc opens the game's menu, holding Esc leaves fullscreen (Chrome and Edge; elsewhere Tab opens the menu).
document.addEventListener("fullscreenchange", () => {
	if (document.fullscreenElement) navigator.keyboard?.lock?.(["Escape"]).catch(() => {});
	else navigator.keyboard?.unlock?.();
});
canvas.addEventListener("webglcontextlost", () => problem("The graphics card dropped the game. Reload the page to go on."));

// The bar is the slowest of what has to be ready, so it never stands at the end for long.
const done = { engine: 0, game: 0, shaders: 0 };
const times = window.partyTimes = {}; // seconds after the click, for web/measure.mjs
const at = (what) => { times[what] ??= Math.round(performance.now() / 10) / 100; };
function progress(what, part) {
	done[what] = Math.max(done[what], Math.min(part, 1));
	if (part >= 1) at(what);
	const all = done.engine * 0.3 + done.game * 0.3 + done.shaders * 0.4;
	[...bar.children].forEach((block, i) => block.classList.toggle("on", i < Math.round(all * 12)));
	bar.setAttribute("aria-valuenow", Math.round(all * 100));
	if (done.engine >= 1 && done.game >= 1) note.textContent = done.shaders < 1 ? "Painting the bedroom" : "Waking the aliens";
}

async function get(url, how) { // internet hiccups happen: three tries
	for (let attempt = 1; ; attempt++) {
		try {
			const answer = await fetch(url, how);
			if (answer.ok) return answer;
			throw new Error(`${answer.status} for ${url.split("/").pop()}`);
		} catch (error) {
			if (attempt === 3) throw error;
			await new Promise((go) => setTimeout(go, 700 * attempt));
		}
	}
}

/** Reads a file to the end and tells how far it is. */
async function read(answer, size, what) {
	const all = new Uint8Array(size), reader = answer.body.getReader();
	let at = 0;
	for (;;) {
		const { done: end, value } = await reader.read();
		if (end) break;
		all.set(value, at);
		at += value.length;
		progress(what, at / size);
	}
	if (at !== size) throw new Error(`${what}: ${at} of ${size} bytes`);
	return all;
}

/** Chrome remembers the finished engine for the next visit, but only for an answer that comes straight from the network or its cache. */
async function loadEngine() {
	const answer = await get(FILES.engine.url);
	const copy = answer.clone().body.getReader();
	(async () => {
		for (let at = 0; ;) {
			const { done: end, value } = await copy.read();
			if (end) return progress("engine", 1);
			progress("engine", (at += value.length) / FILES.engine.size);
		}
	})().catch(() => {});
	return WebAssembly.compileStreaming ? WebAssembly.compileStreaming(answer) : WebAssembly.compile(await answer.arrayBuffer());
}

/** The films of the how-to-play screens, one after another, so they are there before anybody needs them. */
async function fetchFilms() {
	if (navigator.connection?.saveData) return;
	for (const url of Object.values(FILES.films)) {
		while (!shop.idle()) await new Promise((go) => setTimeout(go, 500));
		await fetch(url, { priority: "low" }).then((answer) => answer.arrayBuffer()).catch(() => {});
	}
}

const gl = canvas.getContext("webgl2", { alpha: false, antialias: false, depth: true, stencil: false, preserveDrawingBuffer: false, powerPreference: "high-performance" });
const missing = gl ? Engine.getMissingFeatures({ threads: THREADS }) : ["WebGL 2: switch on graphics acceleration in the settings of your browser"];
let shop = null;
/** For the game: which graphics card, which scene is next, and where a film is. */
window.partyCard = () => String(gl.getParameter(gl.getExtension("WEBGL_debug_renderer_info")?.UNMASKED_RENDERER_WEBGL || gl.RENDERER));
window.partyNext = (scene) => { // how many hundredths are missing; the game asks again until it is 0 (Net.change_scene)
	const missing = Math.ceil((1 - shop.ready(scene)) * 100);
	if (missing) { shop.first(scene); shop.most = MANY; soon.hidden = false; }
	return missing;
};
window.partySoon = (scene) => shop.first(scene); // comes after this game: its shaders first, in peace
window.partyThere = () => { shop.most = FEW; shop.wanted = null; soon.hidden = true; };
window.partyFilm = (name) => (FILES.films[name] ? new URL(FILES.films[name], location.href).href : "");

async function start() {
	shop = window.partyShop = new Workshop(gl);
	const engineReady = loadEngine();
	const packReady = get(FILES.game.url).then((answer) => read(answer, FILES.game.size, "game"));
	const shadersReady = (async () => {
		try { if (FILES.shaders && !window.partyRecord) shop.learn(await (await get(FILES.shaders)).json()); } catch (error) { console.warn("No shaders beforehand:", error); }
		// Never wait for good: a card that cannot do it beforehand does it while playing.
		for (const end = performance.now() + 60000; shop.ready("menu") < 1 && performance.now() < end && !gl.isContextLost();) { progress("shaders", shop.ready("menu")); await new Promise((go) => setTimeout(go, 50)); }
		progress("shaders", 1);
	})();
	// The engine's own loader reads both files a second time and hides from Chrome where they came from. So it gets ours.
	const plain = window.fetch.bind(window);
	window.fetch = async (what, how) => {
		const name = new URL(typeof what === "string" ? what : what.url, location.href).pathname.split("/").pop();
		if (name === "index.wasm") return new Response("engine", { headers: { "Content-Type": "application/wasm" } });
		if (name === "index.pck") return new Response(await packReady);
		return plain(what, how);
	};
	WebAssembly.instantiateStreaming = async (_answer, imports) => {
		const module = await engineReady;
		return { module, instance: await WebAssembly.instantiate(module, imports) };
	};
	const game = new Engine(CONFIG);
	engineReady.then(() => at("engine built"));
	await Promise.all([engineReady, packReady, shadersReady, game.init(CONFIG.executable)]);
	at("all ready");
	shop.most = 0; // the engine needs the graphics card for itself now; what later games need comes after the menu
	await new Promise((go) => setTimeout(go, 30)); // so the last words are on screen
	await game.startGame();
	at("started");
	window.fetch = plain;
	await new Promise((go) => requestAnimationFrame(() => requestAnimationFrame(go)));
	at("menu");
	wait.classList.add("away");
	canvas.focus();
	setTimeout(() => (wait.hidden = true), 350);
	shop.most = FEW;
	setTimeout(fetchFilms, 3000);
}

if (missing.length) problem(`This browser cannot run the game. A new Chrome, Edge, Firefox or Safari works. ${missing.join(", ")}`);
else start().catch((error) => {
	console.error(error);
	problem(`The game did not start. Reload the page to try again. (${error?.message || error})`);
});
