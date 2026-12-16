# Review policy

Status: proposed by the project owner for approval. Until approved, the rules in
`docs/METHOD_MODULES.md` and `docs/planning/college-level-standard.md` still apply.

## Principle

Every player-facing claim is labelled with what has actually been checked, and by whom.
We never label something "reviewed" unless a named person reviewed it, with a date.
This policy changes *when* expert review happens, not whether the label is honest.

## Tiers

| Tier | What it covers | Before release | After release |
|---|---|---|---|
| 1. Mechanics, balance, UI | Simulation rules, numbers, screens, scoring | Automated tests, harness verify, owner play-through | Tuning from player data |
| 2. Legal and safety content | Statements of law, regulation, standards, safety rules | Research against three trusted primary sources, cited; owner sign-off | Named qualified reviewer, with date |
| 3. Other languages | Any text outside English and Spanish | Machine translation labelled "not reviewed" in the game | Native speaker and subject expert review |
| English and Spanish | All player-facing text in these two | Owner verification (owner is the reviewer for these) | Optional further review |

## Rules for tier 2 (legal and safety)

1. Use three primary sources (law text, regulator guidance, recognised standards). Record each in the module's `sources` with a jurisdiction, a type and a checked date.
2. Where the three disagree, the module states the disagreement and does not pick one silently.
3. The in-game label reads "Research-based, not reviewed by a qualified person" until the named review is recorded.
4. A tier 2 module may ship before review only if it is labelled and cited. It must not be used as a qualification or certificate.

## Rules for tier 3 (other languages)

1. Text ships in the game only when it is labelled "machine translated, not reviewed".
2. The language is not presented as complete until a native speaker reviews it.

## What does not change

- The `review.state` field is set to `reviewed` only with a real reviewer's name and date.
- No issue is closed by hand. Human-gated issues stay open until the named person signs off.
- Releases stay with the owner.
- Every change still goes through the merge gate, and central files stay single-writer.

## Open decisions for the owner

1. Which three sources are the standard for each jurisdiction in tier 2.
2. Whether tier 2 content may ship before review, or must wait for it.
3. Who the named reviewers are, post-release.
