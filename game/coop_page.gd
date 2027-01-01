extends RefCounted

## The one web page of a shared factory (#209), for players and watchers. It holds no rules: it shows what coop_session.gd
## answers and sends commands back. All text reaches the page through textContent. The floor is a grid of buttons, so it
## works with a keyboard, a mouse and a finger. The code is kept in the page only, so a reload asks for it again.

const L=preload("res://game/ui/localization.gd")
const DUTY_NAMES={"floor":"Floor and machines","supply":"Material and repairs","crew":"Crew and order limit"}
const SHARED_NAMES={"start":"start the clock","next":"go to the next shift","expand":"pay for the expansion","bridge":"take the emergency funding","answer":"prepare for tomorrow's problem"}
const TEXT=["Shared factory","Join code","Join","You are player %s: %s.","You are watching.","Player %s","here","away","Shift %s, %s","The clock is running.","The clock is stopped.","The shift is over.",
	"Cash","On time: %s of %s","Stop the clock","Player %s asks: %s?","Agree","Say no","Take it back","Waiting for another player to agree.","Ask the others: %s","Floor","Free tile","Receiving","Dispatch","Wall",
	"Build here","Turn a quarter","Move it","Choose the new tile.","Sell it","Service it","Choose a tile to build, move or service.","Material","%s: %s in stock, %s on the way","Buy from %s for %s","Buy a spare part (%s in stock)",
	"Crew","Teach a new step","Hire somebody (%s)","Orders on the floor at once: %s","Fewer","More","Orders","due %s","late","What happened","No reply from the host. Trying again.","You have won the campaign.","wear %s","Tomorrow: %s","Cancel"]

static func html() -> String:
	var words: Dictionary={}
	for key in TEXT+DUTY_NAMES.values()+SHARED_NAMES.values(): words[key]=L.t(key)
	return PAGE.replace("__LANG__",TranslationServer.get_locale().left(2)).replace("__NAMES__",JSON.stringify({"duties":DUTY_NAMES,"shared":SHARED_NAMES})).replace("__WORDS__",JSON.stringify(words).replace("<","\\u003c"))

const PAGE="""<!doctype html>
<html lang="__LANG__"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>Under New Management</title>
<style>:root{color-scheme:light}[hidden]{display:none!important}p{margin:.3rem 0}body{font:16px/1.45 system-ui,sans-serif;margin:0 auto;max-width:82rem;padding:1rem;background:#f4efe6;color:#26211c}
h1{font-size:1.3rem;margin:0 0 .5rem}h2{font-size:1rem;margin:0 0 .4rem}button,input{font:inherit;padding:.35rem .7rem;border:2px solid #26211c;border-radius:.5rem;background:#fffaf2;color:inherit}
button{cursor:pointer}button:disabled{opacity:.5;cursor:default}button:focus-visible{outline:3px solid #1d4ed8;outline-offset:1px}.main{background:#a9431c;color:#fff}
#game{display:grid;grid-template-columns:minmax(0,1.6fr) minmax(16rem,1fr);gap:1rem}@media(max-width:52rem){#game{grid-template-columns:1fr}}
section{background:#fffaf2;border:2px solid #26211c;border-radius:.6rem;padding:.7rem;margin-bottom:1rem}ul{margin:.2rem 0;padding-left:1.1rem}
#floor{display:grid;gap:2px}#floor button{padding:0;aspect-ratio:1;border-width:1px;border-radius:.2rem;background:#d9d2c5;font-size:.7rem;overflow:hidden;min-width:0;line-height:1.1}
#floor .wall{visibility:hidden}#floor .port{background:#f1c27d}#floor .m0,#floor .m4{background:#7fb3a8}#floor .m1,#floor .m5{background:#8fa7cf}#floor .m2,#floor .m3{background:#c5a3cf}
#floor .Broken{background:#c0392b;color:#fff}#floor .chosen{outline:3px solid #a9431c;outline-offset:-1px}.row{display:flex;flex-wrap:wrap;gap:.4rem;align-items:center;margin:.3rem 0}#ask{border-color:#a9431c}.late{color:#a3231a;font-weight:600}</style>
<h1 id="title"></h1>
<form id="join" class="row"><label><span id="codeLabel"></span> <input id="code" autocomplete="off" required maxlength="32"></label> <button id="joinButton" class="main"></button></form>
<p id="status" role="status" aria-live="polite"></p>
<div id="game" hidden><div>
<section><p id="paid" role="status" aria-live="polite" style="white-space:pre-line;font-weight:600"></p><p id="who"></p><p id="clock"></p><p id="goal"></p><div class="row" id="shared"></div></section>
<section id="ask" hidden><p id="question" role="status" aria-live="polite"></p><div class="row" id="answers"></div></section>
<section><h2 id="floorTitle"></h2><div id="floor"></div><p id="picked" role="status" aria-live="polite"></p><div class="row" id="tools"></div></section>
</div><div>
<section><h2 id="supplyTitle"></h2><div id="supply"></div></section>
<section><h2 id="crewTitle"></h2><div id="crew"></div></section>
<section><h2 id="ordersTitle"></h2><ul id="orders"></ul></section>
<section><h2 id="doneTitle"></h2><ul id="done"></ul></section>
</div></div>
<script>
"use strict";
const words = __WORDS__, names = __NAMES__;
const w = (key, ...values) => values.reduce((text, v) => text.replace("%s", () => v), words[key]);
const $ = id => document.getElementById(id);
const el = (tag, text) => { const e = document.createElement(tag); if (text !== undefined) e.textContent = text; return e; };
const spanish = document.documentElement.lang === "es";
const money = v => { const n = Math.abs(v).toLocaleString(spanish ? "es" : "en"); return (v < 0 ? "-" : "") + (spanish ? n + " $" : "$" + n); };
let code = "", view = null, chosen = null, moving = null, turn = 0, drawn = {}, busy = false;
for (const [id, key] of [["title", "Shared factory"], ["codeLabel", "Join code"], ["joinButton", "Join"], ["floorTitle", "Floor"], ["supplyTitle", "Material"], ["crewTitle", "Crew"], ["ordersTitle", "Orders"], ["doneTitle", "What happened"]]) $(id).textContent = w(key);

async function call(body) {
  const response = await fetch("/api", { method: "POST", headers: { "Content-Type": "application/json" }, body: JSON.stringify(body) });
  return response.json();
}
// A command keeps its id when it is sent again after a lost reply, so it cannot happen twice.
async function send(body) {
  if (busy) return;
  busy = true;
  const command = { code, id: Date.now().toString(36) + Math.random().toString(36).slice(2, 10), ...body };
  for (let tries = 0; ; tries++) {
    try {
      const answer = await call(command);
      $("status").textContent = answer.ok ? "" : answer.reason;
      if (answer.ok && ["build", "move", "sell"].includes(body.what)) { moving = null; drawn = {}; }
      break;
    } catch (e) {
      $("status").textContent = w("No reply from the host. Trying again.");
      if (tries === 4) break;
      await new Promise(done => setTimeout(done, 1000));
    }
  }
  busy = false;
  look();
}
const act = (what, more) => send({ action: "do", what, ...more });
function button(text, action, main) { const b = el("button", text); b.type = "button"; if (main) b.className = "main"; b.addEventListener("click", action); return b; }
const mine = duty => view.duties.includes(duty);
const same = (a, b) => a && b && a[0] === b[0] && a[1] === b[1];
// A part is drawn again only when its own facts moved, so the keyboard's place on the page is kept.
function part(id, facts, make) {
  const now = JSON.stringify(facts);
  if (drawn[id] === now) return;
  drawn[id] = now;
  const at = [...$(id).querySelectorAll("button")].indexOf(document.activeElement);
  $(id).replaceChildren(...make());
  if (at >= 0) $(id).querySelectorAll("button")[at]?.focus();
}
function drawFloor() {
  const floor = $("floor"), wide = view.rows[0].length, size = wide + "x" + view.rows.length;
  if (floor.dataset.size !== size) {
    floor.dataset.size = size;
    floor.style.gridTemplateColumns = "repeat(" + wide + ",minmax(0,1fr))";
    floor.replaceChildren();
    view.rows.forEach((row, y) => [...row].forEach((mark, x) => {
      const b = button("", () => pick([x, y]));
      b.tabIndex = x || y ? -1 : 0;
      b.disabled = mark === "#";
      floor.append(b);
    }));
  }
  const cells = floor.children;
  const at = ([x, y]) => cells[y * wide + x];
  const facts = view.rows.flatMap((row, y) => [...row].map((mark, x) => ({ cls: mark === "#" ? "wall" : "", text: "", say: mark === "#" ? w("Wall") : w("Free tile"), x, y })));
  const fact = ([x, y]) => facts[y * wide + x];
  Object.assign(fact(view.receiving), { cls: "port", text: w("Receiving").slice(0, 3), say: w("Receiving") });
  if (!same(view.receiving, view.dispatch)) Object.assign(fact(view.dispatch), { cls: "port", text: w("Dispatch").slice(0, 3), say: w("Dispatch") });
  for (const m of view.machines) for (const c of m.cells) Object.assign(fact(c), { cls: "m" + (m.kind % 6) + (m.broken ? " Broken" : ""), text: m.name.slice(0, 3), say: m.name + ", " + m.state });
  for (const p of view.crew) if (fact(p.at)) { fact(p.at).text = p.name.slice(0, 3); fact(p.at).say += ", " + p.name; }
  for (const f of facts) {
    const b = at([f.x, f.y]), cls = f.cls + (same(chosen, [f.x, f.y]) ? " chosen" : "");
    if (b.className !== cls) b.className = cls;
    if (b.textContent !== f.text) b.textContent = f.text;
    const say = (f.x + 1) + ", " + (f.y + 1) + ": " + f.say;
    if (b.getAttribute("aria-label") !== say) { b.setAttribute("aria-label", say); b.title = say; }
  }
}
// The arrow keys walk over the floor; Tab leaves it.
$("floor").addEventListener("keydown", e => {
  const step = { ArrowLeft: -1, ArrowRight: 1, ArrowUp: -view.rows[0].length, ArrowDown: view.rows[0].length }[e.key];
  if (!step) return;
  e.preventDefault();
  const cells = [...$("floor").children];
  const next = cells[cells.indexOf(document.activeElement) + step];
  if (next && !next.disabled) { document.activeElement.tabIndex = -1; next.tabIndex = 0; next.focus(); }
});
function pick(cell) {
  if (moving) { act("move", { at: moving, to: cell, turn }); return; }
  chosen = cell;
  draw();
}
function draw() {
  const v = view, player = v.player;
  $("who").textContent = (player ? w("You are player %s: %s.", player, v.duties.map(d => w(names.duties[d])).join(", ")) : w("You are watching.")) + " "
    + v.players.map((p, i) => w("Player %s", i + 1) + " (" + p.duties.map(d => w(names.duties[d])).join(", ") + "): " + w(p.here ? "here" : "away")).filter((_, i) => i + 1 !== player).join(" · ");
  $("clock").textContent = [w("Shift %s, %s", v.shift, v.clock), w(v.ended ? "The shift is over." : v.running ? "The clock is running." : "The clock is stopped."), w("Cash") + " " + money(v.cash), w("On time: %s of %s", v.on_time, v.target)].join(" · ");
  if ($("paid").textContent !== (v.paid || "")) $("paid").textContent = v.paid || "";
  $("goal").textContent = (v.won ? w("You have won the campaign.") + " " : "") + v.goal + (v.tomorrow ? " " + w("Tomorrow: %s", v.tomorrow) : "") + (v.save_problem ? " " + v.save_problem : "");
  const ask = (what, answer, name) => button(w("Ask the others: %s", w(names.shared[what])) + (name ? " (" + name + ")" : ""), () => send({ action: "propose", what, answer: answer || "" }), !name && ["start", "next"].includes(what));
  part("shared", [v.running, v.ended, v.proposal, v.answers, player, v.expand, v.bridge], () => !player ? [] : [
    ...(v.running ? [button(w("Stop the clock"), () => send({ action: "stop" }), true)] : []),
    ...(v.running || v.proposal.n ? [] : [ask(v.ended ? "next" : "start")]),
    ...(v.proposal.n ? [] : [...v.answers.filter(a => !a.chosen).map(a => ask("answer", a.id, a.name + (a.cost ? " " + money(a.cost) : ""))), ...(v.expand ? [ask("expand")] : []), ...(v.bridge ? [ask("bridge")] : [])])]);
  $("ask").hidden = !v.proposal.n;
  if (v.proposal.n) {
    const asked = w(names.shared[v.proposal.what]) + (v.proposal.name ? " (" + v.proposal.name + (v.proposal.cost ? " " + money(v.proposal.cost) : "") + ")" : ""), own = v.proposal.by === player;
    const text = w("Player %s asks: %s?", v.proposal.by, asked) + (own ? " " + w("Waiting for another player to agree.") : "");
    if ($("question").textContent !== text) $("question").textContent = text;
    const say = yes => send({ action: "reply", proposal: v.proposal.n, yes });
    part("answers", [v.proposal.n, player], () => !player ? [] : own ? [button(w("Take it back"), () => say(false))] : [button(w("Agree"), () => say(true), true), button(w("Say no"), () => say(false))]);
  }
  drawFloor();
  const machine = chosen && v.machines.find(m => m.cells.some(c => same(c, chosen)));
  const free = chosen && !machine;
  $("picked").textContent = moving ? w("Choose the new tile.") : machine ? machine.name + " · " + machine.state + " · " + w("wear %s", machine.wear) : free ? (chosen[0] + 1) + ", " + (chosen[1] + 1) + ": " + w("Free tile") : w("Choose a tile to build, move or service.");
  part("tools", [chosen, moving, turn, machine && machine.name, v.duties, v.kinds], () => [
    ...(moving ? [button(w("Cancel"), () => { moving = null; draw(); })] : []),
    ...(!moving && free && mine("floor") ? v.kinds.map((k, i) => button(k.name + " " + money(k.cost), () => act("build", { kind: i, to: chosen, turn }))) : []),
    ...((free || moving) && mine("floor") ? [button(w("Turn a quarter") + " (" + turn * 90 + "°)", () => { turn = (turn + 1) % 4; draw(); })] : []),
    ...(!moving && machine && mine("floor") ? [button(w("Move it"), () => { moving = chosen; draw(); }), button(w("Sell it"), () => act("sell", { at: chosen }))] : []),
    ...(!moving && machine && mine("supply") ? [button(w("Service it") + " " + money(v.service_cost), () => act("service", { at: chosen }))] : [])]);
  part("supply", [v.stock, v.spares, v.duties], () => [...v.stock.flatMap((s, kind) => {
    const row = el("div"); row.className = "row";
    if (mine("supply")) row.append(...s.costs.map((cost, supplier) => {
      const b = button(v.suppliers[supplier] + " " + money(cost), () => act("buy", { kind, supplier }));
      b.title = w("Buy from %s for %s", v.suppliers[supplier], money(cost));
      b.setAttribute("aria-label", s.name + ": " + b.title);
      return b;
    }));
    return [el("div", w("%s: %s in stock, %s on the way", s.name, s.have, s.coming)), row];
  }), ...(mine("supply") ? [button(w("Buy a spare part (%s in stock)", v.spares), () => act("spare"))] : [])]);
  part("crew", [v.crew.map(p => [p.i, p.name, p.task, p.skills]), v.limit, v.duties, v.hire_cost], () => {
    const limit = el("div", w("Orders on the floor at once: %s", v.limit) + " "); limit.className = "row";
    if (mine("crew")) limit.append(button(w("Fewer"), () => act("limit", { to: view.limit - 1 })), button(w("More"), () => act("limit", { to: view.limit + 1 })));
    return [...v.crew.map(p => { const row = el("div", p.name + ": " + p.skills.join(", ") + " · " + p.task + " "); row.className = "row"; if (mine("crew")) row.append(button(w("Teach a new step"), () => act("train", { person: p.i }))); return row; }),
      limit, ...(mine("crew") ? [button(w("Hire somebody (%s)", money(v.hire_cost)), () => act("hire"))] : [])];
  });
  part("orders", v.orders, () => v.orders.map(o => { const li = el("li", o.name + " · " + o.status + " · " + (o.late ? w("late") : w("due %s", o.due))); if (o.late) li.className = "late"; return li; }));
  part("done", v.done, () => v.done.map(d => el("li", w("Player %s", d.by) + ": " + d.text)));
}
async function look() {
  if (!code) return;
  try {
    const answer = await call({ code, action: "view" });
    if (!answer.ok) { $("status").textContent = answer.reason; if (!view) code = ""; return; }
    if (!view) { $("join").hidden = true; $("game").hidden = false; }
    view = answer;
    draw();
  } catch (e) { $("status").textContent = w("No reply from the host. Trying again."); }
}
$("join").addEventListener("submit", e => { e.preventDefault(); code = $("code").value.trim(); $("status").textContent = ""; look(); });
setInterval(look, 1500);
</script>
</html>
"""
