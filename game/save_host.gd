extends "res://game/market_host.gd"

## #230, #151: learner saves held centrally on the training provider's own computer (docs/SELF_HOSTING.md).
## Runs only when the game is started with `-- --save-host`. The game itself never talks to it: a learner
## exports a portable save in the game, uploads it on this host's page, and downloads it in any other browser
## to import it there. The HTTP plumbing, limits and headers are the class market host's (market_host.gd).

const Store=preload("res://game/sim/save_store.gd")
const SAVE_FLAG="--save-host"
const SAVE_PORT=8911

static func saves_requested(args: PackedStringArray=OS.get_cmdline_user_args()) -> bool:
	return SAVE_FLAG in args

static func start_saves(game: Node) -> void:
	game.set_process(false)
	game.hide()
	game.get_tree().root.add_child.call_deferred(load("res://game/save_host.gd").new())
	game.queue_free()

func _init() -> void:
	# A save is sent whole, plus room for the JSON around it.
	max_body=Store.MAX_SAVE_BYTES+4096

func _ready() -> void:
	var chosen: Dictionary={"port":str(SAVE_PORT),"folder":"user://class_saves","lang":"en","bind":"*","hosts":""}
	for arg in OS.get_cmdline_user_args():
		var pair: PackedStringArray=arg.split("=",true,1)
		if pair.size()==2 and chosen.has(pair[0]): chosen[pair[0]]=pair[1]
	for entry in chosen.hosts.split(",",false): allowed_hosts.append(entry.strip_edges().to_lower())
	L.install()
	L.select_locale(chosen.lang)
	Engine.max_fps=30
	var opened=Store.open(chosen.folder)
	var problem: String=opened if opened is String else ""
	if problem.is_empty():
		session=opened
		if start(chosen.port.to_int(),chosen.bind)!=OK: problem="The port cannot be opened. Is a host already running?"
	var lines: Array=[L.t(problem),ProjectSettings.globalize_path(chosen.folder)]
	if problem.is_empty():
		lines=[L.t("Class save host is running. Close this window to stop it."),L.f("Learners open: %s",", ".join(Array(IP.get_local_addresses()).filter(private_address).map(func(a): return "http://%s:%d" % [a,server.get_local_port()]))),
			L.f("Instructor code: %s",session.host_code),L.f("Class folder: %s",ProjectSettings.globalize_path(chosen.folder)),
			L.t("Use it only on a network you trust, or behind HTTPS: codes and saves travel unencrypted.")]
	for line in lines: print(line)
	var label=Label.new()
	label.text="\n".join(lines)
	label.position=Vector2(32,32)
	add_child(label)
	if not problem.is_empty() and DisplayServer.get_name()=="headless": get_tree().quit(1)

func page() -> String:
	var words: Dictionary={}
	for key in TEXT: words[key]=L.t(key)
	return PAGE.replace("__LANG__",TranslationServer.get_locale().left(2)).replace("__WORDS__",JSON.stringify(words).replace("<","\\u003c"))

const TEXT=["Class saves","Learner or instructor code","Open","Revision %s is on the class server.","No save on the class server yet.",
	"Download my save","Upload a portable save","Upload","Replace the class server's save with mine","Uploading…",
	"Saved on the class server as revision %s.","No reply from the class server. Your save is not stored there yet. Press Upload again.",
	"Export a portable save in the game, upload it here, then download it in any browser and import it in the game.",
	"Learner codes","Revision","Revoked","Revoke","Add learner codes","Add","Code","Yes","No"]

const PAGE="""<!doctype html>
<html lang="__LANG__"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>Under New Management</title>
<style>body{font:16px/1.5 system-ui,sans-serif;margin:1rem auto;max-width:60rem;padding:0 1rem}label,form{display:block;margin:.5rem 0}
table{border-collapse:collapse;width:100%}th,td{border:1px solid #888;padding:.2rem .5rem;text-align:left}input,button{font:inherit;padding:.2rem .4rem}</style>
<h1 id="title"></h1>
<form id="open"><label><span id="codeLabel"></span> <input id="code" autocomplete="off" required maxlength="32"></label> <button id="openButton"></button></form>
<p id="status" role="status" aria-live="polite"></p>
<div id="learner" hidden>
<p id="help"></p><p id="revision"></p>
<button id="download"></button>
<form id="upload"><label><span id="fileLabel"></span> <input id="file" type="file" accept=".json,application/json" required></label> <button id="uploadButton"></button></form>
<button id="replace" hidden></button>
</div>
<div id="instructor" hidden>
<form id="add"><label><span id="addLabel"></span> <input id="count" type="number" min="1" max="50" value="1" required></label> <button id="addButton"></button></form>
<div id="roster"></div>
</div>
<script>
"use strict";
const words = __WORDS__;
const w = (key, ...values) => values.reduce((text, v) => text.replace(/%[sd]/, v), words[key]);
const $ = id => document.getElementById(id);
const el = (tag, text) => { const e = document.createElement(tag); if (text !== undefined) e.textContent = text; return e; };
let code = "", revision = 0, pending = null;
for (const [id, key] of [["title", "Class saves"], ["codeLabel", "Learner or instructor code"], ["openButton", "Open"], ["download", "Download my save"],
  ["fileLabel", "Upload a portable save"], ["uploadButton", "Upload"], ["replace", "Replace the class server's save with mine"],
  ["help", "Export a portable save in the game, upload it here, then download it in any browser and import it in the game."],
  ["addLabel", "Add learner codes"], ["addButton", "Add"]]) $(id).textContent = w(key);

// The host reads ASCII only, so every other character travels as a JSON escape.
const ascii = text => text.replace(/[\\u007f-\\uffff]/g, c => "\\\\u" + c.charCodeAt(0).toString(16).padStart(4, "0"));
async function call(body) {
  const response = await fetch("/api", { method: "POST", headers: { "Content-Type": "application/json" }, body: ascii(JSON.stringify(body)) });
  return response.json();
}
function roster(answer) {
  const table = el("table"), head = table.createTHead().insertRow();
  for (const h of ["Code", "Revision", "Revoked", ""]) { const th = el("th", h && w(h)); th.scope = "col"; head.append(th); }
  const body = table.createTBody();
  for (const row of answer.learners) {
    const tr = body.insertRow();
    for (const value of [row.code, row.revision, w(row.revoked ? "Yes" : "No")]) tr.append(el("td", value));
    const cell = el("td");
    if (!row.revoked) {
      const button = el("button", w("Revoke"));
      button.addEventListener("click", async () => show(await call({ code, action: "revoke", learner: row.code })));
      cell.append(button);
    }
    tr.append(cell);
  }
  $("roster").replaceChildren(el("h2", w("Learner codes")), table);
}
function show(answer) {
  $("status").textContent = answer.ok ? "" : answer.reason;
  if (!answer.ok) return;
  $("instructor").hidden = !answer.instructor;
  $("learner").hidden = !!answer.instructor;
  if (answer.instructor) { roster(answer); return; }
  revision = answer.revision;
  $("revision").textContent = revision ? w("Revision %s is on the class server.", revision) : w("No save on the class server yet.");
}
$("open").addEventListener("submit", async e => {
  e.preventDefault();
  code = $("code").value.trim();
  try {
    const answer = await call({ code, action: "load" });
    if (!answer.ok) { const host = await call({ code, action: "roster" }); show(host.ok ? host : answer); }
    else show(answer);
  } catch (error) { $("status").textContent = w("No reply from the class server. Your save is not stored there yet. Press Upload again."); }
});
$("download").addEventListener("click", async () => {
  const answer = await call({ code, action: "load" });
  show(answer);
  if (!answer.ok || !answer.save) return;
  const link = el("a");
  link.href = URL.createObjectURL(new Blob([answer.save], { type: "application/json" }));
  link.download = "under-new-management-save.json";
  link.click();
  URL.revokeObjectURL(link.href);
});
async function upload(base, replacing) {
  $("replace").hidden = true;
  $("status").textContent = w("Uploading…");
  try {
    const answer = await call({ ...pending, revision: base, replace: replacing });
    if (answer.conflict) { revision = answer.revision; $("replace").hidden = false; $("status").textContent = answer.reason; return; }
    if (!answer.ok) { $("status").textContent = answer.reason; return; }
    pending = null;
    show(answer);
    $("status").textContent = w("Saved on the class server as revision %s.", answer.revision);
  } catch (error) { $("status").textContent = w("No reply from the class server. Your save is not stored there yet. Press Upload again."); }
}
$("upload").addEventListener("submit", async e => {
  e.preventDefault();
  const text = await $("file").files[0].text();
  // The same file sent again keeps its id, so a lost reply cannot store it twice.
  if (!pending || pending.save !== text) pending = { code, action: "save", id: Date.now().toString(36) + Math.random().toString(36).slice(2, 10), save: text };
  upload(revision, false);
});
// Only after the learner chose to: the newer save on the server is replaced, never merged.
$("replace").addEventListener("click", () => { if (pending) upload(revision, true); });
$("add").addEventListener("submit", async e => { e.preventDefault(); show(await call({ code, action: "add", count: Number($("count").value) })); });
</script>
</html>
"""
