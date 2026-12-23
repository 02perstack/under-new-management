"""Label every open issue with its state and keep one status comment on it.

python harness/issue_status.py          # show what would change
python harness/issue_status.py --write  # apply (needs `gh` signed in)

It reads records (requirement rows, merged and open PRs, sub-issues, labels). It does not
read code against each acceptance criterion, and the comment says so.
"""
import collections
import json
import pathlib
import re
import subprocess
import sys
import time

REPO = "02perstack/under-new-management"
MARKER = "<!-- status-sync -->"
STATUS_ISSUE = 1228
# Set by a person and kept by this script, in order of precedence.
STICKY = [
    ("status:deferred", {"status:deferred", "v2-deferred"}),
    ("status:waiting-decision", {"status:waiting-decision"}),
    ("status:waiting-person", {"status:waiting-person", "awaiting-human-check"}),
]
LABELS = {
    "status:to-build": ("Agent work left", "0E8A16"),
    "status:waiting-person": ("Needs a check, sign-off or action by a person", "FEF2C0"),
    "status:waiting-decision": ("Needs an owner decision", "D93F0B"),
    "status:deferred": ("Not to be built until the owner says", "C5DEF5"),
    "status:ready-to-close": ("All sub-issues closed; owner to check and close", "5319E7"),
}
LINK = re.compile(r"(?i)\b(?:part of|closes|fixes|resolves)\s+(#\d+(?:(?:\s*,\s*|\s+and\s+)#\d+)*)")


def catalogued_methods(body):
    """Count unstarted methods in the owner-approved, detached method catalogue."""
    return len(re.findall(r"^\|\s*#\d+\s*\|.*\|\s*Catalogued, not started\s*\|\s*$",
                          body or "", re.MULTILINE))


def classify(labels, children, rows=(), catalogued=0):
    for status, triggers in STICKY:
        if triggers & set(labels):
            return status
    # The native sub-issue graph excludes intentionally detached, unstarted methods.
    # Open direct requirements also contradict a ready-to-close status.
    if catalogued or any(r["status"] != "implemented" for r in rows):
        return "status:to-build"
    # The lesson is built; what is left is a check by a person who knows the method.
    if "draft-built" in labels:
        return "status:waiting-person"
    if children and all(c["state"] == "CLOSED" for c in children):
        return "status:ready-to-close"
    return "status:to-build"


def pr_links(prs):
    out = collections.defaultdict(set)
    for pr in prs:
        for match in LINK.finditer(f"{pr['title']}\n{pr.get('body') or ''}"):
            for number in re.findall(r"\d+", match.group(1)):
                out[int(number)].add(pr["number"])
    return out


def rows_for(number, rows):
    ref = re.compile(rf"#{number}(?!\d)")
    return [r for r in rows if ref.search(f"{r.get('owner', '')} {r.get('description', '')}")]


def comment(status, children, prs, rows, catalogued=0, open_prs=()):
    lines = [MARKER, f"**Status: {LABELS[status][0].lower()}** (`{status}`)", ""]
    if children:
        left = [f"#{c['number']}" for c in children if c["state"] != "CLOSED"]
        lines.append(f"- Sub-issues closed: {len(children) - len(left)} of {len(children)}."
                     + (f" Open: {', '.join(left)}." if left else ""))
    if catalogued:
        lines.append(f"- Catalogued methods not started (outside the linked sub-issue count): {catalogued}.")
    lines.append("- Merged PRs naming this issue: "
                 + (", ".join(f"#{n}" for n in sorted(prs)) if prs else "none found") + ".")
    if open_prs:
        lines.append("- Open PRs naming this issue: " + ", ".join(f"#{n}" for n in sorted(open_prs)) + ".")
    if rows:
        done = sum(r["status"] == "implemented" for r in rows)
        waiting = [r["id"] for r in rows if r["status"] != "implemented"]
        lines.append(f"- Requirement rows: {done} implemented, {len(waiting)} open"
                     + (f" ({', '.join(waiting)})." if waiting else "."))
    lines += ["", "From repository records only: the acceptance criteria were not checked against the code one by one."]
    return "\n".join(lines)


def gh(*args, stdin=None):
    return subprocess.run(["gh", *args], input=stdin, capture_output=True, text=True,
                          encoding="utf-8", check=True).stdout


def fetch():
    query = ("query($endCursor:String){repository(owner:\"02perstack\",name:\"under-new-management\"){"
             "issues(states:OPEN,first:100,after:$endCursor){pageInfo{hasNextPage endCursor}"
             "nodes{number body labels(first:30){nodes{name}} subIssues(first:100){nodes{number state}}}}}}")
    issues = [json.loads(line) for line in gh("api", "graphql", "--paginate", "-f", f"query={query}",
                                              "--jq", ".data.repository.issues.nodes[]").splitlines()]
    prs = json.loads(gh("pr", "list", "--repo", REPO, "--state", "all", "--limit", "5000",
                        "--json", "number,title,body,state"))
    mine = {}
    for line in gh("api", "--paginate", f"repos/{REPO}/issues/comments?per_page=100",
                   "--jq", ".[] | {id, issue_url, body}").splitlines():
        c = json.loads(line)
        if c["body"].startswith(MARKER):
            mine[int(c["issue_url"].rsplit("/", 1)[1])] = c
    return issues, prs, mine


def main(write):
    root = pathlib.Path(__file__).parent
    rows = json.loads((root / "requirements.json").read_text(encoding="utf-8"))
    rows = rows["requirements"] if isinstance(rows, dict) else rows
    issues, prs, mine = fetch()
    links = pr_links(pr for pr in prs if pr["state"] == "MERGED")
    open_links = pr_links(pr for pr in prs if pr["state"] == "OPEN")
    if write:
        for name, (description, colour) in LABELS.items():
            gh("label", "create", name, "--repo", REPO, "--force", "-d", description, "-c", colour)
    totals, changed = collections.Counter(), 0
    for issue in sorted(issues, key=lambda i: i["number"]):
        number = issue["number"]
        if number == STATUS_ISSUE:
            continue
        labels = [n["name"] for n in issue["labels"]["nodes"]]
        children = issue["subIssues"]["nodes"]
        direct_rows = rows_for(number, rows)
        catalogued = catalogued_methods(issue.get("body"))
        status = classify(labels, children, direct_rows, catalogued)
        totals[status] += 1
        body = comment(status, children, links.get(number), direct_rows, catalogued, open_links.get(number, ()))
        stale = [n for n in labels if n in LABELS and n != status]
        old = mine.get(number)
        if status in labels and not stale and old and old["body"] == body:
            continue
        changed += 1
        if not write:
            continue
        if status not in labels or stale:
            edit = ["issue", "edit", str(number), "--repo", REPO, "--add-label", status]
            for name in stale:
                edit += ["--remove-label", name]
            gh(*edit)
        path = f"repos/{REPO}/issues/comments/{old['id']}" if old else f"repos/{REPO}/issues/{number}/comments"
        if not old or old["body"] != body:
            gh("api", path, "-X", "PATCH" if old else "POST", "--input", "-", stdin=json.dumps({"body": body}))
            time.sleep(14)  # GitHub allows about 500 content writes an hour; each issue can take two
        print(number, status, flush=True)
    print(dict(totals), f"changed={changed}", "written" if write else "dry run")


if __name__ == "__main__":
    main("--write" in sys.argv[1:])
