extends RefCounted

## The one web page of the market host (#132), for teams and the instructor. It holds no rules: it shows what
## market_session.gd answers and sends changes back. All text reaches the page through textContent.
## The join code is kept in the page only, never in browser storage, so a reload asks for it again.

const L=preload("res://game/ui/localization.gd")
const Guess=preload("res://game/sim/market_guess.gd")
const TEXT=["Class market","Join code","Join","Send changes","Run the next round","Round %s, %s shifts","The round is running: shift %s of %s.",
	"You are in firm %s as %s.","Sales","Operations","Purchasing","Price per order","Customer markets","Fit a fixture at Assembly (%s)",
	"Machine upgrade","No machine upgrade","Supplier","Sheet stock: %s · open orders: %s","Sent.","No reply from the host. Press Send again.",
	"Rank","Firm","Price","Orders won","Share","Delivered","Profit","Cash","On time","First pass","Role","Join codes","Changes sent by firm: %s",
	"Only your role's choices can be changed. A choice nobody sends stays as it was.",
	"Advert","Customers it serves","Machines and fixtures bought","Public facts","What teams can see of each other's firms. Every team always sees its own.","Only what can be seen from the street","Save the public facts",
	"The instructor has hidden some facts about the other firms.","Study a rival","What is firm %s trying to do? Write a guess before each round.","Its aim, as you see it","What do you see that makes you think so, and what has it decided not to do?","Send the guess",
	"Round %s: %s. %s","Your own aim","What is your firm trying to do? The other firms read this when the market has ended.","Our aim","What does that mean for your choices?","Save the aim",
	"Do not write names of people: the other teams can read this text later.","Guesses in for this round: %s","none","End the market and show the aims","No round can be played after this. End the market?","The market has ended","What each firm was trying to do, and what its rival made of it.",
	"Firm %s","Firm %s, run by the computer","No aim was written.","Price in each round: %s","Firm %s guessed in round %s: %s. %s","Right.","Not its aim.","Nobody guessed about this firm."]

static func words() -> Array: return TEXT+Guess.words()

static func html() -> String:
	var texts: Dictionary={}
	for key in words(): texts[key]=L.t(key)
	# "<" cannot end the script element from inside a JSON string.
	return PAGE.replace("__LANG__",TranslationServer.get_locale().left(2)).replace("__WORDS__",JSON.stringify(texts).replace("<","\\u003c"))

const PAGE="""<!doctype html>
<html lang="__LANG__"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>Under New Management</title>
<style>body{font:16px/1.5 system-ui,sans-serif;margin:1rem auto;max-width:60rem;padding:0 1rem}label,fieldset{display:block;margin:.5rem 0}
table{border-collapse:collapse;width:100%}th,td{border:1px solid #888;padding:.2rem .5rem;text-align:left}input,select,button,textarea{font:inherit;padding:.2rem .4rem}textarea{display:block;width:100%;box-sizing:border-box}section{border-top:2px solid #888;margin-top:1rem}td{overflow-wrap:anywhere}#table{overflow-x:auto}</style>
<h1 id="title"></h1>
<form id="join"><label><span id="codeLabel"></span> <input id="code" autocomplete="off" required maxlength="32"></label> <button id="joinButton"></button></form>
<p id="status" role="status" aria-live="polite"></p>
<p id="round"></p><p id="note"></p>
<form id="team" hidden></form>
<button id="run" hidden></button> <button id="end" hidden></button>
<div id="table"></div>
<section id="reveal" hidden></section>
<section id="guess" hidden></section>
<section id="aim" hidden></section>
<section id="facts" hidden></section>
<div id="codes"></div>
<script>
"use strict";
const words = __WORDS__;
const w = (key, ...values) => values.reduce((text, v) => text.replace(/%[sd]/, () => v), words[key] ?? key);
const $ = id => document.getElementById(id);
const el = (tag, text) => { const e = document.createElement(tag); if (text !== undefined) e.textContent = text; return e; };
const cap = role => w(role[0].toUpperCase() + role.slice(1));
let code = "", view = null, shown = "", pending = null;
$("title").textContent = w("Class market");
$("codeLabel").textContent = w("Join code");
$("joinButton").textContent = w("Join");
$("run").textContent = w("Run the next round");
$("end").textContent = w("End the market and show the aims");
$("end").addEventListener("click", () => { if (confirm(w("No round can be played after this. End the market?"))) tell({ action: "end" }); });

async function call(body) {
  // The host reads ASCII only, so a letter with an accent travels as its number.
  const sent = JSON.stringify(body).replace(/[\\u007f-\\uffff]/g, c => "\\\\u" + c.charCodeAt(0).toString(16).padStart(4, "0"));
  const response = await fetch("/api", { method: "POST", headers: { "Content-Type": "application/json" }, body: sent });
  return response.json();
}
function grid(heads, rows) {
  const table = el("table"), head = table.createTHead().insertRow();
  for (const h of heads) { const th = el("th", h); th.scope = "col"; head.append(th); }
  const body = table.createTBody();
  for (const row of rows) { const tr = body.insertRow(); for (const value of row) tr.append(el("td", value)); }
  return table;
}
const dash = (v, f) => v === null || v === undefined ? "–" : f(v);
const percent = v => dash(v, x => Math.round(x * 100) + "%");
const money = v => dash(v, x => { const n = Math.round(x).toLocaleString(document.documentElement.lang); return document.documentElement.lang === "es" ? n + " $" : "$" + n; });

function field(form, name, label, input) {
  const wrap = el("label", label + " ");
  input.name = name;
  input.disabled = !view.fields.includes(name);
  wrap.append(input);
  form.append(wrap);
}
function options(names, values, selected) {
  const select = el("select");
  names.forEach((n, i) => select.add(new Option(n, values[i], false, values[i] === selected)));
  return select;
}
function check(on) { const box = el("input"); box.type = "checkbox"; box.checked = on; return box; }
function drawForm() {
  const form = $("team"), draft = view.draft;
  form.replaceChildren(el("p", w("Only your role's choices can be changed. A choice nobody sends stays as it was.")));
  const price = el("input"); price.type = "number"; price.min = 1; price.step = 1; price.required = true; price.value = draft.price;
  field(form, "price", w("Price per order"), price);
  const markets = el("fieldset"); markets.append(el("legend", w("Customer markets")));
  view.markets.forEach((name, i) => field(markets, "markets", name, Object.assign(check(draft.markets.includes(i)), { value: i })));
  form.append(markets);
  field(form, "fixture", w("Fit a fixture at Assembly (%s)", money(view.fixture_cost)), check(draft.fixture));
  field(form, "upgrade", w("Machine upgrade"), options([w("No machine upgrade"), ...view.upgrades.map(u => u.name + " (" + money(u.cost) + ")")],
    [-1, ...view.upgrades.map(u => u.station)], draft.upgrade));
  field(form, "advert", w("Advert"), options(view.adverts.map(a => w(a)), view.adverts.map((_, i) => i), draft.advert ?? 0));
  field(form, "supplier", w("Supplier"), options(view.suppliers, view.suppliers.map((_, i) => i), draft.supplier));
  form.append(el("button", w("Send changes")));
}
// A part of the page is built again only when what it shows has changed, so typing is not lost; the keyboard stays where it was.
const built = {};
function part(id, data, build) {
  const box = $(id), key = JSON.stringify(data);
  box.hidden = !data;
  if (!data || built[id] === key) return;
  built[id] = key;
  const at = box.contains(document.activeElement) ? document.activeElement.name : "";
  box.replaceChildren(...build(data));
  if (at) (box.querySelector('[name="' + at + '"]:enabled') || box.querySelector("input,select,textarea,button"))?.focus();
}
function button(name, label, press) { const b = el("button", label); b.type = "button"; b.name = name; b.addEventListener("click", press); return b; }
function area(name, label, value) {
  const wrap = el("label", label), box = el("textarea");
  box.name = name; box.rows = 2; box.maxLength = 200; box.value = value || "";
  wrap.append(box);
  return wrap;
}
async function tell(body) {
  try {
    const answer = await call({ code, ...body });
    $("status").textContent = answer.ok ? w("Sent.") : answer.reason;
    if (answer.ok) look();
  } catch (e) { $("status").textContent = w("No reply from the host. Press Send again."); }
}
// An aim and the reason for it; the guess and the team's own aim are the same form.
function aimForm(action, title, about, choose, why, send, rows) {
  const now = rows.find(r => r.round === view.round) || (action === "aim" ? rows[rows.length - 1] : null), form = el("form");
  const pick = options(view.aims.map(a => w(a)), view.aims.map((_, i) => i), now ? now.aim : 0);
  pick.name = "pick";
  const label = el("label", choose + " ");
  label.append(pick);
  const press = el("button", send); press.name = "send";
  const text = area("text", why, now?.text);
  text.lastChild.required = true;
  form.append(el("p", about), label, text, el("p", w("Do not write names of people: the other teams can read this text later.")), press);
  form.addEventListener("submit", e => { e.preventDefault(); tell({ action, aim: Number(pick.value), text: form.elements.text.value }); });
  const list = el("ul");
  for (const r of rows) list.append(el("li", w("Round %s: %s. %s", r.round, w(view.aims[r.aim]), r.text)));
  return [el("h2", title), form, list];
}
function drawFacts(data) {
  const box = el("fieldset");
  box.append(el("legend", w("What teams can see of each other's firms. Every team always sees its own.")));
  const boxes = data.all.map(fact => {
    const one = check(data.open.includes(fact)), wrap = el("label", " " + factName(fact));
    one.name = "fact_" + fact; one.value = fact;
    wrap.prepend(one); box.append(wrap);
    return one;
  });
  return [el("h2", w("Public facts")), box,
    button("street", w("Only what can be seen from the street"), () => boxes.forEach(b => b.checked = data.street.includes(b.value))), " ",
    button("save", w("Save the public facts"), () => tell({ action: "facts", facts: boxes.filter(b => b.checked).map(b => b.value) }))];
}
function drawReveal(rows) {
  const out = [el("h2", w("The market has ended")), el("p", w("What each firm was trying to do, and what its rival made of it."))];
  for (const r of rows) {
    const list = el("ul");
    for (const a of r.aims) list.append(el("li", w("Round %s: %s. %s", a.round, w(view.aims[a.aim]), a.text)));
    if (!r.aims.length) list.append(el("li", w("No aim was written.")));
    list.append(el("li", w("Price in each round: %s", r.prices.map(money).join(", "))));
    for (const g of r.guesses) list.append(el("li", w("Firm %s guessed in round %s: %s. %s", g.by, g.round, w(view.aims[g.aim]), g.text) + (g.right === null ? "" : " " + w(g.right ? "Right." : "Not its aim."))));
    if (!r.guesses.length) list.append(el("li", w("Nobody guessed about this firm.")));
    out.push(el("h3", w(r.computer ? "Firm %s, run by the computer" : "Firm %s", r.firm)), list);
  }
  return out;
}
const FACTS = { price: ["Price", money], orders: ["Orders won", v => dash(v, x => x)], share: ["Share", percent], sales: ["Delivered", v => dash(v, x => x)], profit: ["Profit", money], cash: ["Cash", money],
  on_time: ["On time", percent], quality: ["First pass", percent], advert: ["Advert", v => dash(v, x => w(view.adverts[x]))], customers: ["Customers it serves", v => dash(v, x => x.map(m => view.market_names[m]).join(", ") || "–")], machines: ["Machines and fixtures bought", v => dash(v, x => x)] };
const factName = fact => w(FACTS[fact][0]);
function draw() {
  $("round").textContent = view.running ? w("The round is running: shift %s of %s.", view.played, view.shifts) : w("Round %s, %s shifts", view.round, view.shifts);
  const facts = Object.keys(FACTS).filter(f => view.host || view.ended || view.facts.includes(f) || !["advert", "customers", "machines"].includes(f));
  $("table").replaceChildren(grid([w("Rank"), w("Firm"), ...facts.map(factName)], view.table.map(r => [r.rank || "–", r.firm, ...facts.map(f => FACTS[f][1](r[f]))])));
  if (!view.host && !view.ended && facts.some(f => !view.facts.includes(f))) $("table").append(el("p", w("The instructor has hidden some facts about the other firms.")));
  part("reveal", view.ended ? view.reveal : null, drawReveal);
  part("facts", view.host && !view.ended ? { all: view.all_facts, open: view.facts, street: view.street, running: view.running } : null, drawFacts);
  part("guess", !view.host && !view.ended ? { round: view.round, rows: view.study.guesses } : null, d => aimForm("guess", w("Study a rival"), w("What is firm %s trying to do? Write a guess before each round.", view.study.rival),
    w("Its aim, as you see it"), w("What do you see that makes you think so, and what has it decided not to do?"), w("Send the guess"), d.rows));
  part("aim", !view.host && !view.ended ? { round: view.round, rows: view.study.aims } : null, d => aimForm("aim", w("Your own aim"), w("What is your firm trying to do? The other firms read this when the market has ended."),
    w("Our aim"), w("What does that mean for your choices?"), w("Save the aim"), d.rows));
  $("end").hidden = !view.host || view.ended || view.round < 2;
  $("end").disabled = view.running;
  $("run").hidden = !view.host || view.ended;
  $("run").disabled = view.running;
  $("team").hidden = !!view.host || view.ended;
  if (!view.host) $("codes").replaceChildren();
  if (view.host) {
    $("note").textContent = view.save_problem || w("Changes sent by firm: %s", view.revisions.map((n, i) => (i + 1) + ": " + n).join(", ")) + (view.ended ? "" : " " + w("Guesses in for this round: %s", view.guessed.join(", ") || w("none")));
    $("codes").replaceChildren(el("h2", w("Join codes")), grid([w("Firm"), w("Role"), w("Join code")], view.codes.map(c => [c.firm, cap(c.role), c.code])));
    return;
  }
  $("note").textContent = w("You are in firm %s as %s.", view.firm, cap(view.role)) + " " + w("Sheet stock: %s · open orders: %s", view.stock, view.open) + " " + view.note;
  // Redraw only when the team's decision or the round moved, so typing is not overwritten.
  const now = view.round + ":" + view.revision;
  if (now !== shown) { shown = now; drawForm(); }
}
async function look() {
  if (!code) return;
  try {
    const answer = await call({ code, action: "view" });
    if (!answer.ok) { $("status").textContent = answer.reason; return; }
    view = answer;
    draw();
  } catch (e) { /* the next look tries again */ }
}
$("join").addEventListener("submit", e => { e.preventDefault(); code = $("code").value.trim(); shown = ""; $("status").textContent = ""; look(); });
$("run").addEventListener("click", async () => {
  const answer = await call({ code, action: "run", round: view.round });
  $("status").textContent = answer.ok ? "" : answer.reason;
  look();
});
$("team").addEventListener("submit", async e => {
  e.preventDefault();
  const form = $("team"), changes = {};
  for (const name of view.fields) {
    if (name === "markets") changes.markets = [...form.querySelectorAll('[name="markets"]:checked')].map(b => Number(b.value));
    else if (name === "fixture") changes.fixture = form.elements.fixture.checked;
    else changes[name] = Number(form.elements[name].value);
  }
  // The same change sent again keeps its id, so a lost reply cannot apply it twice.
  const same = pending && pending.text === JSON.stringify(changes);
  if (!same) pending = { text: JSON.stringify(changes), body: { code, action: "decide", id: Date.now().toString(36) + Math.random().toString(36).slice(2, 10), round: view.round, revision: view.revision, changes } };
  try {
    const answer = await call(pending.body);
    pending = null;
    $("status").textContent = answer.ok ? w("Sent.") : answer.reason;
    shown = "";
    look();
  } catch (error) { $("status").textContent = w("No reply from the host. Press Send again."); }
});
setInterval(look, 5000);
</script>
</html>
"""
