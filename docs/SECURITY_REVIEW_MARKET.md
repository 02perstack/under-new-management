# Security self-assessment: class market server (#1015)

**For training providers and security reviewers.** What was checked in the [class market](CLASSROOM.md) server, what was fixed and which risks remain. It describes the code on 15 December 2026; line numbers refer to that version.

**Result:** nine findings. Four were fixed and five were accepted as risks, with advice for the provider. One of the five has been fixed since (finding 9).

**This is a project-internal review carried out by an AI tool (Claude Code, model Claude Opus 5.5) at the project owner's request (owner decision of 15 December 2026, recorded on #1015 and #563). It is not an independent review, not a penetration test and not a certification.** A provider who needs an independent review must arrange one.

| | |
|---|---|
| Reviewer | Claude Code (AI tool), for the project owner |
| Date | 15 December 2026 |
| Revision reviewed | `ee7c36c` (main), fixes on branch `fix/d1-market-security` |
| Configuration | Default options of `--market-host`; tests on one Windows 11 computer over loopback |
| Tests | `tests/market_session_tests.gd` (ACC-1610 to ACC-1613, ACC-2300) |

## Scope

- `game/market_host.gd`: the TCP listener and HTTP handling.
- `game/sim/market_session.gd`: codes, roles, decisions, rounds and the session files.
- `game/market_page.gd`: the one web page and its script.
- How the host is started (`game/main.gd`, `options()`), what it prints and what it writes.

Out of scope: hosting choice (#1014), the single-player game, saves and imports other than the market session files, the SCORM package, Godot itself, the operating system and the network.

## Method

Line-by-line reading of the three files above against these questions: input validation at the network boundary; authentication and authorisation between instructor and teams; denial of service from oversized, slow or malformed requests; path traversal; injection into the page, headers, JSON or files; secrets in logs and files; the default bind address; what a provider must configure. The threat list in the #1015 and #563 comments (join codes, facilitator authority, class isolation, tampering and replay, impersonation, oversized payloads, rate limits, expiry, page output, session life, retention, logs) was used as a checklist. Findings are grouped by OWASP ASVS 4.0.3 chapter only; no requirement-level ASVS mapping was done.

One cost was measured: `respond()` on a 4 KB request still arriving takes about 0.55 ms per call on the review computer. Fixes have automated tests over a real loopback connection. Nothing was tried across two computers, on Wi-Fi or with a packaged build.

Detailed attack steps are kept out of this public file, as `SECURITY.md` asks; each finding names the weakness and the fix.

## Findings

Severity is for the documented use: a class on a local network the instructor trusts.

| # | Severity | Where | Finding | Outcome |
|---|---|---|---|---|
| 1 | Medium | `game/market_host.gd:87` | One computer could take all 256 connection places and hold each for the 10-second limit, again and again, so the class could not reach the host. (ASVS V13) | **Fixed.** At most 16 connections per address (`MAX_PER_ADDRESS`). Test: "One computer holds at most 16 connections". |
| 2 | Low | `game/market_host.gd:102` | A request still arriving was re-checked byte by byte every frame. 256 slow senders cost about 140 ms a frame, which slowed rounds and every page about fourfold. (V13) | **Fixed.** The request is checked only when new bytes arrive. With finding 1, one computer costs at most about 9 ms a frame. Test: "A request that arrives in pieces is still answered". |
| 3 | Low | `game/market_host.gd:126-128` | The `Host` header was not checked, so a web page on the internet could rename its own site to the host's address (DNS rebinding) and reach the market from inside a student's browser. Without a code it could only guess codes. (V14) | **Fixed.** Requests whose `Host` is not an IP address or `localhost` get 421. Students must open the host by number, which is what the window shows. Test: "A site renamed to this computer is refused". |
| 4 | Low | `game/market_host.gd:155` | Another site could show the page inside a frame and trick a joined instructor into pressing "Run the next round". (V14) | **Fixed.** `frame-ancestors 'none'` in the page's Content-Security-Policy. Test: "No other site can frame the page". |
| 5 | Medium | `game/market_host.gd:3-5` | Plain HTTP: anyone who can watch the network can read join codes, including the instructor code, and act with them. (V9) | **Accepted risk**, as already stated in `docs/CLASSROOM.md`. Adding TLS needs certificates a classroom cannot manage. Mitigation for providers: open the instructor page on the host computer itself at `http://127.0.0.1:8910`, so the instructor code never crosses the network. |
| 6 | Low | `game/market_host.gd:31` | The default `bind=*` listens on every network adapter, including a public, VPN or mobile-hotspot one. (V14) | **Accepted risk.** The right adapter differs per classroom and cannot be chosen safely in advance. Mitigation: `bind=<LAN address>`, firewall allowing private networks only, no port forwarding. |
| 7 | Low | `game/sim/market_session.gd:61-63` | No limit on wrong-code attempts. (V2) | **Accepted risk.** Team codes are 40 random bits from `Crypto`, the instructor code 64. With finding 1 one computer makes at most about 480 attempts a second; finding a team code among 90 would take it months, the instructor code longer than any course. A wrong code gets one fixed answer and changes nothing. |
| 8 | Low | `game/sim/market_session.gd:61-63` | Codes never expire and cannot be withdrawn during a session; students of one role in one firm share a code. (V3) | **Accepted risk** by design (no accounts). To withdraw all codes, stop the host and start a new `folder`; the old class can be continued only by keeping its folder. |
| 9 | Info | `game/market_host.gd:58-60` | The instructor code is shown in the window and printed, so it also lands in Godot's log in the user data folder. (V7) | **Fixed on 28 December 2026** (#1559): codes are shown in the window only, or kept in `codes.txt` in the session folder when there is no window. Test: `tests/network_policy_tests.gd`. Before that it was accepted: the session folder in the same user folder already holds every code. No join code, request or refusal is logged. A problem report from a later game run reads only that run's log. |

### Checked with no finding

- **Request limits** (`game/market_host.gd:13-18, 108-138`): 4 KB of headers and 4 KB of body, 10 seconds a connection, ASCII only, no NUL, two paths, `Content-Length` must be a whole number from 1 to 4096, one request a connection. Deep JSON nesting is refused (existing test).
- **Cross-site requests**: `/api` takes only `Content-Type: application/json`, which another site cannot send without a preflight the host never answers.
- **Authorisation** (`game/sim/market_session.gd:74-134`): the code alone decides firm and role; a team code sees and changes only its own firm and only its role's fields; only the instructor code runs rounds; every value is type- and range-checked; stale round or revision is refused; a repeated command id returns its first answer and a different change under the same id is refused; 100 command ids are kept per firm.
- **Class isolation**: one host serves one class from one folder; codes are random per session, so a code of another class is simply unknown.
- **Result tampering**: no request changes results, standings or another firm; results come from the simulation.
- **Path traversal and files**: no file is served; the session folder comes only from the instructor's command line; session files use `store_var`/`get_var` without objects and are length-checked before decoding.
- **Page output** (`game/market_page.gd`): all text reaches the page through `textContent`; the word list inside the script has `<` escaped; no learner-typed text was shown to others at the time of this review (since 28 December 2026 teams can type texts of at most 300 characters that others read, #1736; they are checked for length and control characters, sent as ASCII and shown through `textContent`; the page asks for no names); the join code stays in page memory, not browser storage; `Cache-Control: no-store`, `nosniff`, `default-src 'none'`.
- **Response headers**: built from constants and numbers only.
- **Data retention**: no names or personal data are collected; deleting the session folder removes the class.

### Residual risks a provider takes on

- Anyone on the same network can open the join page, and many computers together can still flood the host.
- Codes and decisions travel unencrypted (finding 5).
- `script-src 'unsafe-inline'` stays, because the page is one self-contained file; it is safe only while no outside text is placed in the page unescaped.
- A crafted session file in the instructor's own user folder could stop the host. Whoever can write there already controls the account.

## Ways to protect the traffic

For finding 5 (#1802), compared on 28 December 2026 by an AI tool. The question for each way: what must a teacher do, and what does a browser accept? A page opened by number, such as `http://192.168.1.20:8910`, is the normal case.

| Way | What the teacher does | What the browser does | Protects against a listener? |
|---|---|---|---|
| **A. Plain HTTP with a warning** (today) | Reads one page, uses a trusted network | Opens the page and may call it "not secure" | No |
| **B. Certificate made on the spot** | Nothing more, but must tell every learner to click past a warning | Shows a full-page warning on every device. Learners are trained to ignore exactly the warning that protects them. | Against a listener, yes. Against somebody posing as the host, only if each learner compares the certificate's fingerprint. |
| **C. Own certificate authority on every device** | Has IT install a certificate on each device first | Opens without a warning | Yes. Fits managed computers, not learners' own phones. |
| **D. Public certificate for a real name** | Needs a domain name, a renewed certificate and a name server entry for the room | Opens without a warning | Yes. Work for an IT department, not for a teacher. |
| **E. HTTPS server in front** | Has IT run a proxy with C or D | As C or D | Yes. The class save host supports it today (`hosts=`). The market and the shared factory do not. |
| **F. The code as a key, in the page** | Nothing | The page itself comes over plain HTTP, so somebody who can change traffic can change the script. Browsers also offer their encryption functions only on secure pages. | Not reliably. It would also be encryption of our own making, which this project does not do. |
| **G. A network without strangers** | Uses a cable, or a small router of the course with its own Wi-Fi password and no internet | As A | Keeps strangers out. Learners in the same room can still listen. |

Public certificate authorities do not issue certificates for names such as `localhost`, and one key shipped with the game would be known to everybody who downloads it ([Let's Encrypt](https://letsencrypt.org/docs/certificates-for-localhost/), page of 31 July 2025, read on 28 December 2026).

**Owner decision, 28 December 2026 (#1805):** shared play stays on plain HTTP, with the warning before each session (A). The reason: every way that a browser accepts needs certificates that a teacher cannot manage. Finding 5 stays an accepted risk. We recommend G for a class, and E to organisations with an IT department. E for the market and the shared factory is not planned; a provider who needs it can ask.

## What a human still has to check

- An independent reviewer, if a provider or the owner requires one.
- Two or more real computers on a classroom network, a packaged build, the Windows firewall prompt and a 30-firm class (#100 PF07).
- That printed and shown codes match the guidance in `docs/CLASSROOM.md` for the provider's own setup.
