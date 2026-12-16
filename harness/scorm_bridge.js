// #145: SCORM 1.2 bridge. Reports completion, pass or fail, and a 0..100 score; nothing else leaves the page.
(function () {
  "use strict";
  function find(w) {
    for (var i = 0; w && i < 10; i++) {
      try {
        if (w.API) return w.API;
        if (w.parent === w) break;
        w = w.parent;
      } catch (e) { break; }  // a frame from another origin
    }
    return null;
  }
  var api = find(window) || (window.opener ? find(window.opener) : null);
  var open = !!api && String(api.LMSInitialize("")) === "true";
  function get(key) { return String(api.LMSGetValue(key)); }
  function set(key, value) { return String(api.LMSSetValue(key, String(value))) === "true"; }
  function commit() { return String(api.LMSCommit("")) === "true"; }
  if (open && ["", "not attempted"].indexOf(get("cmi.core.lesson_status")) >= 0) {
    set("cmi.core.lesson_status", "incomplete");
    commit();
  }
  window.unmScorm = {
    // The best result of the attempt stands, so replaying a passed case cannot turn it into a fail.
    finish: function (score) {
      if (!open) return false;
      var ok = true, status = get("cmi.core.lesson_status");
      if (typeof score === "number" && isFinite(score)) {
        var kept = parseFloat(get("cmi.core.score.raw"));
        // #1016: cut to two decimals, never round up, so 74.999 cannot become a pass.
        var best = Math.floor(Math.max(0, Math.min(100, score), isFinite(kept) ? kept : 0) * 100) / 100;
        var mark = parseFloat(get("cmi.student_data.mastery_score"));
        if (!isFinite(mark)) mark = (window.unmCase || {}).passMark;
        ok = set("cmi.core.score.min", 0) && set("cmi.core.score.max", 100) && set("cmi.core.score.raw", best);
        // A case without a pass mark (null: its outcome cannot tell a pass) is completed with its score, never failed.
        status = typeof mark === "number" && isFinite(mark) ? (best >= mark ? "passed" : "failed") : (status === "passed" ? status : "completed");
      } else if (status !== "passed" && status !== "failed") {
        status = "completed";
      }
      ok = set("cmi.core.lesson_status", status) && ok;
      return commit() && ok;
    }
  };
  window.addEventListener("pagehide", function () {
    if (!open) return;
    open = false;
    api.LMSFinish("");
  });
})();
