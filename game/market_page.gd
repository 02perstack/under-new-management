extends RefCounted

## The one web page of the market host (#132), for teams and the instructor. It holds no rules: it shows what
## market_session.gd answers and sends changes back. All text reaches the page through textContent.
## The join code is kept in the page only, never in browser storage, so a reload asks for it again.

const L=preload("res://game/ui/localization.gd")
const Guess=preload("res://game/sim/market_guess.gd")
const Board=preload("res://game/sim/market_board.gd")
const Deals=preload("res://game/sim/market_deals.gd")
const Rule=preload("res://game/sim/market_rule.gd")
const TEXT=["Class market","Join code","Join","Send changes","Run the next round","Round %s, %s shifts","The round is running: shift %s of %s.",
	"You are in firm %s as %s.","Sales","Operations","Purchasing","Price per order","Customer markets","Fit a fixture at Assembly (%s)",
	"Machine upgrade","No machine upgrade","Supplier","Sheet stock: %s · open orders: %s","Sent.","No reply from the host. Press Send again.",
	"Rank","Firm","Price","Orders won","Share","Delivered","Profit","Cash","On time","First pass","Role","Join codes","Changes sent by firm: %s",
	"Only your role's choices can be changed. A choice nobody sends stays as it was.",
	"Advert","Customers it serves","Machines and fixtures bought","Public facts","What teams can see of each other's firms. Every team always sees its own.","Only what can be seen from the street","Save the public facts",
	"The instructor has hidden some facts about the other firms.","Study a rival","What is firm %s trying to do? Write a guess before each round.","Its aim, as you see it","What do you see that makes you think so, and what has it decided not to do?","Send the guess",
	"Round %s: %s. %s","Your own aim","What is your firm trying to do? The other firms read this when the market has ended.","Our aim","What does that mean for your choices?","Save the aim",
	"Do not write names of people: the other teams can read this text later.","Guesses in for this round: %s","none","End the market and show the aims","No round can be played after this. End the market?","The market has ended","What each firm was trying to do, and what its rival made of it.",
	"Firm %s","Firm %s, run by the computer","No aim was written.","Price in each round: %s","Firm %s guessed in round %s: %s. %s","Right.","Not its aim.","Nobody guessed about this firm.",
	"Open a meeting of every board","The boards are meeting. The next round closes the meetings.","Board seat %s","You sit on the board of firm %s, seat %s.","The board of your firm","The board of firm %s","The board is not meeting now.",
	"The plan now: %s","Price %s · customers: %s · supplier: %s · new fixture: %s · machine upgrade: %s","Yes","No","Ask one question","Ask this","Or write your own short question","Ask your own question",
	"The board asks:","Your answer, and why you keep the plan or change it","Send the answer","The team answers: %s","The team has not answered yet.","Votes for the plan: %s · against: %s","Agree with the plan","Refuse the plan","You agreed.","You refused.",
	"The board refuses this plan. Change it before the round, or the firm plays its last plan again and pays %s for an adviser.","Minutes of the meetings","Round %s, firm %s: %s","The plan before the meeting: %s","The plan that was played: %s","No board has met yet.",
	"Agreements between firms","Two firms can share a cost or a customer. Rivals who agree on prices, or on who serves whom, cheat their customers, so no such agreement is on this list.","Promise: %s","Offer an agreement","Agreement","To firm","What your firm promises, in your own words","Send the offer",
	"Agreements kept","Agreements broken","Deposit asked for the next one","The market remembers. A firm that broke an agreement must put down a deposit for the next one, and no computer rival agrees with it.",
	"%s: firm %s and firm %s","waiting for an answer","starts with the next round","running","kept","refused","broken by firm %s","Rounds left: %s","Firm %s wrote: %s","Accept and promise this","Refuse","Take the offer back","Leave from the next round, without telling them","Stay after all","Your firm leaves with the next round. The partner sees it when that round is over.",
	"Orders sent to the partner: %s","Paid by the partner, or back from the supplier: %s","Deposit of firm %s: %s",
	"In the news","New rule: %s","Nobody knows yet whether a rule will come. Getting ready costs %s now, and %s once a rule is published.","It holds from round %s. Then a firm that is not ready pays %s for every order for %s.","It holds now. A firm that is not ready pays %s for every order for %s.",
	"Buyers of these orders prefer a firm that has its own equipment for the rule. A firm can also stop serving them: sales chooses the customers.","Your firm is ready for the rule.","Your firm buys papers for every order.","Get ready for the rule","Do nothing about it","%s: %s","%s: %s for every order",
	"Bring a new rule into the market","Teams see signs two rounds before it holds, and the notice one round before.","Rule","Holds from round","Bring this rule","The first signs come in round %s. From round %s this rule holds: %s.",
	"Who was ready","First step","Paid to get ready","Papers and penalties","Orders under the rule","Profit since the first signs","at the first signs","after the notice","when it already held","never","stopped serving these customers",
	"Play a bad year again","Firm %s earned the least. Another team can take it over at the start of its worst round.","Team that takes over","Open the replay","Firm %s plays firm %s again from round %s.","You now run firm %s from round %s on. The other firms do what they did the first time.","Run the next round of the replay",
	"The first time","This time","Round %s","Both histories met the same events and the same rivals. What differs comes from the decisions, and from what the rivals made of them.","not played yet"]

static func words() -> Array: return TEXT+Guess.words()+Board.words()+Deals.words()+Rule.words()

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
<button id="run" hidden></button> <button id="meet" hidden></button> <button id="end" hidden></button>
<div id="table"></div>
<section id="replay" hidden></section>
<section id="reveal" hidden></section>
<section id="board" hidden></section>
<section id="news" hidden></section>
<section id="deals" hidden></section>
<section id="guess" hidden></section>
<section id="aim" hidden></section>
<section id="rule" hidden></section>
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
$("meet").textContent = w("Open a meeting of every board");
$("meet").addEventListener("click", () => tell({ action: "board" }));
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
  const rule = view.rule;
  if (rule.phase && rule.phase !== "dropped" && rule.way !== "equip") {
    const ways = [["", w("Do nothing about it")], ["equip", w("%s: %s", w(rule.equip), money(rule.cost))]];
    if (rule.phase !== "sign" && !rule.way) ways.push(["paper", w("%s: %s for every order", w(rule.paper), money(rule.each))]);
    field(form, "ready", w("Get ready for the rule"), options(ways.map(x => x[1]), ways.map(x => x[0]), draft.ready ?? ""));
  }
  form.append(el("button", w("Send changes")));
}
// A part of the page is built again only when what it shows has changed, so typing is not lost; the keyboard stays where it was.
const built = {};
function part(id, data, build) {
  const box = $(id), key = JSON.stringify(data);
  box.hidden = !data;
  if (!data || built[id] === key) return;
  built[id] = key;
  const typed = [...box.querySelectorAll("textarea")].filter(t => t.value !== t.defaultValue).map(t => [t.name, t.defaultValue, t.value]);
  const at = box.contains(document.activeElement) ? document.activeElement.name : "";
  box.replaceChildren(...build(data));
  for (const [name, was, text] of typed) { const t = box.querySelector('textarea[name="' + name + '"]'); if (t && t.defaultValue === was) t.value = text; }
  if (at) (box.querySelector('[name="' + at + '"]:enabled') || box.querySelector("input,select,textarea,button"))?.focus();
}
function button(name, label, press) { const b = el("button", label); b.type = "button"; b.name = name; b.addEventListener("click", press); return b; }
function area(name, label, value) {
  const wrap = el("label", label), box = el("textarea");
  box.name = name; box.rows = 2; box.maxLength = 200; box.defaultValue = value || "";
  wrap.append(box);
  return wrap;
}
async function tell(body, box) {
  try {
    const answer = await call({ code, ...body });
    $("status").textContent = answer.ok ? w("Sent.") : answer.reason;
    if (answer.ok && box) box.value = "";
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
const value = v => typeof v !== "object" ? v : "money" in v ? money(v.money) : percent(v.percent);
const question = q => q.own ?? w(q.text, ...q.values.map(value));
const planText = p => w("Price %s · customers: %s · supplier: %s · new fixture: %s · machine upgrade: %s", money(p.price), p.markets.map(m => view.market_names[m]).join(", ") || "–", view.supplier_names[p.supplier], w(p.fixture ? "Yes" : "No"), p.machine || w("none")) + (p.ready ? " · " + w("Get ready for the rule") : "");
function minutes(rows) {
  const out = rows.length ? [el("h3", w("Minutes of the meetings"))] : [];
  for (const m of [...rows].reverse()) {
    const list = el("ul");
    for (const q of m.asked) list.append(el("li", question(q)));
    if (m.answer) list.append(el("li", w("The team answers: %s", m.answer)));
    list.append(el("li", w("Votes for the plan: %s · against: %s", m.yes, m.no)), el("li", w("The plan before the meeting: %s", planText(m.before))), el("li", w("The plan that was played: %s", planText(m.after))));
    out.push(el("p", w("Round %s, firm %s: %s", m.round, m.firm, w(m.said, money(view.adviser)))), list);
  }
  return out;
}
function drawBoard(data) {
  const out = [el("h2", view.seat ? w("The board of firm %s", view.firm) : w("The board of your firm"))], room = data.board.room;
  if (!room) return [...out, el("p", w("The board is not meeting now.")), ...minutes(data.board.minutes)];
  if (view.seat) {
    out.push(el("p", w("The plan now: %s", planText(room.plan))));
    if (room.asked.length < 3) {
      const left = room.questions.map((q, i) => [question(q), i]).filter(q => !room.asked.map(question).includes(q[0]));
      const pick = options(left.map(q => q[0]), left.map(q => q[1]), -1), label = el("label", w("Ask one question") + " "), own = area("own", w("Or write your own short question"));
      pick.name = "pick"; pick.style.maxWidth = "100%"; label.append(pick);
      if (left.length) out.push(label, button("ask", w("Ask this"), () => tell({ action: "ask", question: Number(pick.value) })));
      out.push(own, button("askOwn", w("Ask your own question"), () => tell({ action: "ask", text: own.lastChild.value }, own.lastChild)));
    }
  }
  if (room.asked.length) {
    const list = el("ul");
    for (const q of room.asked) list.append(el("li", question(q)));
    out.push(el("p", w("The board asks:")), list);
    if (view.seat) out.push(el("p", room.answer ? w("The team answers: %s", room.answer) : w("The team has not answered yet.")));
    else {
      const box = area("answer", w("Your answer, and why you keep the plan or change it"), room.answer);
      box.lastChild.maxLength = 300;
      out.push(box, button("reply", w("Send the answer"), () => tell({ action: "answer", text: box.lastChild.value })));
    }
  }
  if (view.seat && room.answer) out.push(button("yes", w("Agree with the plan"), () => tell({ action: "vote", yes: true })), " ", button("no", w("Refuse the plan"), () => tell({ action: "vote", yes: false })));
  if (typeof room.vote === "boolean") out.push(el("p", w(room.vote ? "You agreed." : "You refused.")));
  out.push(el("p", w("Votes for the plan: %s · against: %s", room.votes.yes, room.votes.no)));
  if (room.votes.no > room.votes.yes) out.push(el("p", w("The board refuses this plan. Change it before the round, or the firm plays its last plan again and pays %s for an adviser.", money(view.adviser))));
  return [...out, ...minutes(data.board.minutes)];
}
function drawDeals(data) {
  const out = [el("h2", w("Agreements between firms")), el("p", w("Two firms can share a cost or a customer. Rivals who agree on prices, or on who serves whom, cheat their customers, so no such agreement is on this list.")),
    el("p", w("The market remembers. A firm that broke an agreement must put down a deposit for the next one, and no computer rival agrees with it.")),
    grid(["Firm", "Agreements kept", "Agreements broken", "Deposit asked for the next one"].map(h => w(h)), data.records.map(r => [r.firm, r.kept, r.broken, money(r.deposit)]))];
  const states = { offered: "waiting for an answer", agreed: "starts with the next round", running: "running", kept: "kept", refused: "refused", broken: "broken by firm %s" };
  for (const d of [...data.deals].reverse()) {
    const kind = view.kinds[d.kind], list = el("ul"), open = ["agreed", "running"].includes(d.state);
    out.push(el("h3", w("%s: firm %s and firm %s", w(kind.name), ...d.firms) + " · " + w(states[d.state], d.broke.join(", "))));
    list.append(el("li", w("Promise: %s", w(kind.promise))));
    d.texts.forEach((t, i) => { if (t) list.append(el("li", w("Firm %s wrote: %s", d.firms[i], t))); });
    if (open) list.append(el("li", w("Rounds left: %s", d.left)));
    d.deposit.forEach((n, i) => { if (n) list.append(el("li", w("Deposit of firm %s: %s", d.firms[i], money(n)))); });
    const side = d.firms.indexOf(view.firm);
    if (side >= 0 && d.kind === 1 && d.state !== "offered") list.append(el("li", w("Orders sent to the partner: %s", d.sent[side])));
    if (side >= 0 && d.money[side]) list.append(el("li", w("Paid by the partner, or back from the supplier: %s", money(d.money[side]))));
    out.push(list);
    if (side < 0) continue;
    if (d.state === "offered" && side === 1) {
      const text = area("promise" + d.id, w("What your firm promises, in your own words"));
      out.push(text, button("accept" + d.id, w("Accept and promise this"), () => tell({ action: "reply", id: d.id, yes: true, text: text.lastChild.value })), " ", button("refuse" + d.id, w("Refuse"), () => tell({ action: "reply", id: d.id, yes: false })));
    }
    if (d.state === "offered" && side === 0) out.push(button("back" + d.id, w("Take the offer back"), () => tell({ action: "leave", id: d.id, leave: true })));
    if (open) {
      const going = d.leaving.includes(view.firm);
      if (going) out.push(el("p", w("Your firm leaves with the next round. The partner sees it when that round is over.")));
      out.push(button("leave" + d.id, w(going ? "Stay after all" : "Leave from the next round, without telling them"), () => tell({ action: "leave", id: d.id, leave: !going })));
    }
  }
  if (view.host) return out;
  const kinds = el("ul"), form = el("form"), others = data.records.map(r => r.firm).filter(f => f !== view.firm);
  for (const k of view.kinds) kinds.append(el("li", w(k.name) + ". " + w(k.effect) + " " + w("Promise: %s", w(k.promise))));
  const kind = options(view.kinds.map(k => w(k.name)), view.kinds.map((_, i) => i), 0), to = options(others, others, others[0]), text = area("offer", w("What your firm promises, in your own words")), send = el("button", w("Send the offer"));
  kind.name = "kind"; to.name = "to"; text.lastChild.required = true; send.name = "send";
  for (const [label, input] of [["Agreement", kind], ["To firm", to]]) { const wrap = el("label", w(label) + " "); wrap.append(input); form.append(wrap); }
  form.append(text, send);
  form.addEventListener("submit", e => { e.preventDefault(); tell({ action: "offer", kind: Number(kind.value), to: Number(to.value), text: text.lastChild.value }, text.lastChild); });
  return [...out, el("h3", w("Offer an agreement")), kinds, form];
}
function drawNews(rule) {
  const who = view.market_names[rule.market], out = [el("h2", rule.name ? w("New rule: %s", w(rule.name)) : w("In the news")), el("p", w(rule.text))];
  if (rule.phase === "sign") out.push(el("p", w("Nobody knows yet whether a rule will come. Getting ready costs %s now, and %s once a rule is published.", money(rule.cost), money(rule.later))));
  else out.push(el("p", rule.phase === "notice" ? w("It holds from round %s. Then a firm that is not ready pays %s for every order for %s.", rule.starts, money(rule.penalty), who) : w("It holds now. A firm that is not ready pays %s for every order for %s.", money(rule.penalty), who)),
    el("p", w("Buyers of these orders prefer a firm that has its own equipment for the rule. A firm can also stop serving them: sales chooses the customers.")));
  if (rule.way) out.push(el("p", w(rule.way === "equip" ? "Your firm is ready for the rule." : "Your firm buys papers for every order.")));
  return out;
}
const WHEN = { sign: "at the first signs", notice: "after the notice", force: "when it already held", "": "never" };
function drawRule(data) {
  const out = [];
  if (data.plan && !data.plan.name) {
    const form = el("form"), pick = options(data.rules.map(r => w(r)), data.rules.map((_, i) => i), 0), from = el("input"), send = el("button", w("Bring this rule"));
    from.type = "number"; from.min = from.value = view.round + 2; from.name = "starts"; pick.name = "id"; send.name = "send";
    for (const [label, input] of [["Rule", pick], ["Holds from round", from]]) { const wrap = el("label", w(label) + " "); wrap.append(input); form.append(wrap); }
    form.append(send);
    form.addEventListener("submit", e => { e.preventDefault(); tell({ action: "rule", id: Number(pick.value), starts: Number(from.value) }); });
    out.push(el("h2", w("Bring a new rule into the market")), el("p", w("Teams see signs two rounds before it holds, and the notice one round before.")), form);
  }
  if (data.plan?.name) out.push(el("p", w("The first signs come in round %s. From round %s this rule holds: %s.", data.plan.starts - 2, data.plan.starts, w(data.plan.name))));
  if (data.table.length) out.push(el("h3", w("Who was ready")), grid(["Firm", "First step", "Paid to get ready", "Papers and penalties", "Orders under the rule", "Profit since the first signs"].map(h => w(h)),
    data.table.map(r => [r.firm, w(r.way === "left" ? "stopped serving these customers" : WHEN[r.when]), money(r.spent), money(r.charged), r.orders, money(r.profit)])));
  return out;
}
function drawReplay(data) {
  const out = [el("h2", w("Play a bad year again"))], r = data.replay;
  if (r.firm) {
    out.push(el("p", view.replay_team ? w("You now run firm %s from round %s on. The other firms do what they did the first time.", r.firm, r.from) : w("Firm %s plays firm %s again from round %s.", r.by, r.firm, r.from)));
    const rows = [];
    for (const c of r.compare) for (const [name, f] of [["The first time", c.first], ["This time", c.second]])
      rows.push([w("Round %s", c.round), w(name), ...(f ? [money(f.price), f.orders, f.sales, percent(f.on_time), money(f.profit), money(f.cash)] : [w("not played yet"), "", "", "", "", ""])]);
    out.push(grid(["Round %s", "", "Price", "Orders won", "Delivered", "On time", "Profit", "Cash"].map(h => h ? w(h, "") : ""), rows), el("p", w("Both histories met the same events and the same rivals. What differs comes from the decisions, and from what the rivals made of them.")));
  }
  if (view.host && (!r.firm || r.done)) {
    const teams = Array.from({ length: view.teams }, (_, i) => i + 1).filter(t => t !== view.weakest), pick = options(teams, teams, teams[0]), label = el("label", w("Team that takes over") + " ");
    pick.name = "team"; label.append(pick);
    out.push(el("p", w("Firm %s earned the least. Another team can take it over at the start of its worst round.", view.weakest)));
    if (teams.length) out.push(label, button("open", w("Open the replay"), () => tell({ action: "replay", team: Number(pick.value) })));
  }
  return out;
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
  view.replay_team = !!(view.replay?.firm && !view.host && !view.ended);
  const again = view.replay?.firm && !view.replay.done;
  part("replay", view.replay?.firm || (view.host && view.ended) ? { replay: view.replay } : null, drawReplay);
  part("reveal", view.ended ? view.reveal : null, drawReveal);
  part("facts", view.host && !view.ended ? { all: view.all_facts, open: view.facts, street: view.street, running: view.running } : null, drawFacts);
  const team = !view.host && !view.seat && !view.replay_team;
  part("board", view.replay_team ? null : view.host ? (view.minutes.length ? { minutes: view.minutes } : null) : { board: view.board }, d => view.host ? minutes(d.minutes) : drawBoard(d));
  part("news", !view.host && !view.seat && !view.ended && view.rule.phase ? view.rule : null, drawNews);
  part("rule", (view.host && !view.ended) || view.rule_table.length ? { round: view.round, table: view.rule_table, plan: view.host && !view.ended ? { ...view.rule_plan, name: view.rules[view.rule_plan.id] } : null, rules: view.rules } : null, drawRule);
  part("deals", !view.seat && !view.replay_team && (!view.host || view.deals.length) && !view.ended ? { deals: view.deals, records: view.records } : null, drawDeals);
  part("guess", team && !view.ended ? { round: view.round, rows: view.study.guesses } : null, d => aimForm("guess", w("Study a rival"), w("What is firm %s trying to do? Write a guess before each round.", view.study.rival),
    w("Its aim, as you see it"), w("What do you see that makes you think so, and what has it decided not to do?"), w("Send the guess"), d.rows));
  part("aim", team && !view.ended ? { round: view.round, rows: view.study.aims } : null, d => aimForm("aim", w("Your own aim"), w("What is your firm trying to do? The other firms read this when the market has ended."),
    w("Our aim"), w("What does that mean for your choices?"), w("Save the aim"), d.rows));
  $("meet").hidden = !view.host || view.ended || view.round < 2 || view.meeting;
  $("meet").disabled = view.running;
  $("end").hidden = !view.host || view.ended || view.round < 2;
  $("end").disabled = view.running;
  $("run").hidden = !view.host || (view.ended && !again);
  $("run").textContent = w(again ? "Run the next round of the replay" : "Run the next round");
  $("run").disabled = view.running || (again && view.replay.running);
  $("team").hidden = !!view.host || !!view.seat || view.ended;
  if (!view.host) $("codes").replaceChildren();
  if (view.host) {
    $("note").textContent = view.save_problem || w("Changes sent by firm: %s", view.revisions.map((n, i) => (i + 1) + ": " + n).join(", ")) + (view.ended ? "" : " " + w("Guesses in for this round: %s", view.guessed.join(", ") || w("none"))) + (view.meeting ? " " + w("The boards are meeting. The next round closes the meetings.") : "");
    $("codes").replaceChildren(el("h2", w("Join codes")), grid([w("Firm"), w("Role"), w("Join code")], [...view.codes.map(c => [c.firm, cap(c.role), c.code]), ...view.seats.map(c => [c.firm, w("Board seat %s", c.seat), c.code])]));
    return;
  }
  if (view.seat) { $("note").textContent = w("You sit on the board of firm %s, seat %s.", view.firm, view.seat); return; }
  $("note").textContent = w("You are in firm %s as %s.", view.firm, cap(view.role)) + " " + w("Sheet stock: %s · open orders: %s", view.stock, view.open) + " " + view.note;
  // Redraw only when the team's decision or the round moved, so typing is not overwritten.
  const now = view.replay_team + ":" + view.round + ":" + view.revision + ":" + view.rule.phase;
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
  const answer = await call({ code, action: "run", round: view.ended ? view.replay.round : view.round });
  $("status").textContent = answer.ok ? "" : answer.reason;
  look();
});
$("team").addEventListener("submit", async e => {
  e.preventDefault();
  const form = $("team"), changes = {};
  for (const name of view.fields) {
    if (!form.querySelector('[name="' + name + '"]')) continue;
    if (name === "markets") changes.markets = [...form.querySelectorAll('[name="markets"]:checked')].map(b => Number(b.value));
    else if (name === "fixture") changes.fixture = form.elements.fixture.checked;
    else if (name === "ready") changes.ready = form.elements.ready.value;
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
