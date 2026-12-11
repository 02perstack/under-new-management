extends RefCounted

## The one web page of the market host (#132), for teams and the instructor. It holds no rules: it shows what
## market_session.gd answers and sends changes back. All text reaches the page through textContent.
## The join code is kept in the page only, never in browser storage, so a reload asks for it again.

const L=preload("res://game/ui/localization.gd")
const TEXT=["Class market","Join code","Join","Send changes","Run the next round","Round %s, %s shifts","The round is running: shift %s of %s.",
	"You are in firm %s as %s.","Sales","Operations","Purchasing","Price per order","Customer markets","Fit a fixture at Assembly (%s)",
	"Machine upgrade","No machine upgrade","Supplier","Sheet stock: %s · open orders: %s","Sent.","No reply from the host. Press Send again.",
	"Rank","Firm","Price","Orders won","Share","Delivered","Profit","Cash","On time","First pass","Role","Join codes","Changes sent by firm: %s",
	"Only your role's choices can be changed. A choice nobody sends stays as it was."]

static func html() -> String:
	var words: Dictionary={}
	for key in TEXT: words[key]=L.t(key)
	# "<" cannot end the script element from inside a JSON string.
	return PAGE.replace("__LANG__",TranslationServer.get_locale().left(2)).replace("__WORDS__",JSON.stringify(words).replace("<","\\u003c"))

const PAGE="""<!doctype html>
<html lang="__LANG__"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>Under New Management</title>
<style>body{font:16px/1.5 system-ui,sans-serif;margin:1rem auto;max-width:60rem;padding:0 1rem}label,fieldset{display:block;margin:.5rem 0}
table{border-collapse:collapse;width:100%}th,td{border:1px solid #888;padding:.2rem .5rem;text-align:left}input,select,button{font:inherit;padding:.2rem .4rem}</style>
<h1 id="title"></h1>
<form id="join"><label><span id="codeLabel"></span> <input id="code" autocomplete="off" required maxlength="32"></label> <button id="joinButton"></button></form>
<p id="status" role="status" aria-live="polite"></p>
<p id="round"></p><p id="note"></p>
<form id="team" hidden></form>
<button id="run" hidden></button>
<div id="codes"></div>
<div id="table"></div>
<script>
"use strict";
const words = __WORDS__;
const w = (key, ...values) => values.reduce((text, v) => text.replace(/%[sd]/, v), words[key]);
const $ = id => document.getElementById(id);
const el = (tag, text) => { const e = document.createElement(tag); if (text !== undefined) e.textContent = text; return e; };
const cap = role => w(role[0].toUpperCase() + role.slice(1));
let code = "", view = null, shown = "", pending = null;
$("title").textContent = w("Class market");
$("codeLabel").textContent = w("Join code");
$("joinButton").textContent = w("Join");
$("run").textContent = w("Run the next round");

async function call(body) {
  const response = await fetch("/api", { method: "POST", headers: { "Content-Type": "application/json" }, body: JSON.stringify(body) });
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
  field(form, "supplier", w("Supplier"), options(view.suppliers, view.suppliers.map((_, i) => i), draft.supplier));
  form.append(el("button", w("Send changes")));
}
function draw() {
  $("round").textContent = view.running ? w("The round is running: shift %s of %s.", view.played, view.shifts) : w("Round %s, %s shifts", view.round, view.shifts);
  $("table").replaceChildren(grid(["Rank", "Firm", "Price", "Orders won", "Share", "Delivered", "Profit", "Cash", "On time", "First pass"].map(h => w(h)),
    view.table.map(r => [r.rank || "–", r.firm, money(r.price), dash(r.orders, x => x), percent(r.share), dash(r.sales, x => x), money(r.profit), money(r.cash), percent(r.on_time), percent(r.quality)])));
  $("run").hidden = !view.host;
  $("run").disabled = view.running;
  $("team").hidden = !!view.host;
  if (!view.host) $("codes").replaceChildren();
  if (view.host) {
    $("note").textContent = view.save_problem || w("Changes sent by firm: %s", view.revisions.map((n, i) => (i + 1) + ": " + n).join(", "));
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
