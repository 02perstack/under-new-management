# Scope and rules for an outside security test

**For a security tester from outside the project, and for the owner who asks one.** What to attack, what to leave alone and how to report.

**State on 28 December 2026: a draft. No tester has been asked, and no outside test has been done.** The only review so far is a [self-assessment by an AI tool](SECURITY_REVIEW_MARKET.md). The owner chooses the tester and agrees the dates, the cost and this text (#1550).

## Test this

Test one named commit, with packages built from it. Write the commit in the report.

| Part | Where | Questions worth your time |
|---|---|---|
| Class market | `game/market_host.gd`, `game/sim/market_session.gd`, `game/market_page.gd` | Act as another team or the instructor without their code. Read a file. Run code. Stop the host with little effort. |
| Shared factory | `game/coop_host.gd`, `game/sim/coop_session.gd`, `game/coop_page.gd` | The same, and act beyond your duty or without the agreement of the others. |
| Class save host | `game/save_host.gd`, `game/sim/save_store.gd` | Read or replace another learner's save. Use a revoked code. Store a save the game would refuse. |
| Files from others | Saves, cases, workshops, lesson packs, language packs, brand packs, learner records, study files | Crash the game, write outside its folder, run code, or make it open something without being asked. |
| Browser package | The `Web` package on your own server | Put a script into the page through a file or a brand pack. Read what another site stored. |
| Learning platform package | `harness/scorm.py`, `harness/scorm_bridge.js` | Anything beyond changing your own score, which is known. |
| Network switch | `game/network_policy.gd` | Open a port or a link while `no-network.txt` is there. |
| Offline check | `Check-Package.ps1`, `CHECKSUMS.txt` | Change a file so that the check stays silent although the list matches the published manifest. |

## Do not test this

- **Public systems:** the preview on GitHub Pages, GitHub itself, and any server of a training provider. Use your own copies.
- **Other people:** no messages to players, contributors or the maintainer to obtain access, and no real learner data. Make test data.
- **Floods from many computers.** A host in a classroom cannot stand them, and that is known.
- **Godot itself.** Report such a finding to the Godot project, and tell us that the game is affected.

## Risks we already accept, and that you may challenge

1. Traffic is plain HTTP. Codes and decisions can be read on the same network.
2. The hosts listen on every network adapter unless told otherwise.
3. Wrong codes are not limited, only slowed by the number of connections.
4. Codes do not expire during a session and cannot be withdrawn one by one.
5. A learner can change the score that a browser sends, and the learner record on their own computer.
6. The Windows program is not signed.

Say so if one of them is worse than we think. A written reason is a finding.

## Report

- **Privately,** through [Report a vulnerability](https://github.com/02perstack/under-new-management/security/advisories/new). No details in public issues.
- **At once** if a finding endangers people who use the game today.
- For each finding: the commit, the part, the steps, what an attacker gains, and how sure you are. Rate it for the documented use, a class on a trusted network.
- At the end: what you tested, how long, with which tools, and **what you did not test**.

The published report names the tester, if they agree, the commit, every finding and what is still open. Only the tester closes a finding, after trying the fix. The maintainer does not close one because time has passed.
